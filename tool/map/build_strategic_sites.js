#!/usr/bin/env node
/**
 * Собирает стратегические данные карты:
 *  - реальные столицы;
 *  - реальные морские порты (NGA World Port Index);
 *  - население/ВВП-веса регионов по городам Natural Earth;
 *  - реальный (приближённый) рельеф по географическим поясам;
 *  - прибрежные регионы по линии берега Natural Earth.
 *
 * Запуск:
 *   node tool/map/build_strategic_sites.js \
 *     assets/map/world.json \
 *     /tmp/countries.json \
 *     /tmp/capitals.json \
 *     /tmp/wpi.csv \
 *     /tmp/places.geojson \
 *     /tmp/coastline.geojson \
 *     assets/map/strategic_sites.json
 */
const fs = require('fs');

const [worldPath, countriesPath, capitalsAllPath, capitalsSovereignPath, wpiPath, placesPath, coastPath, outPath] =
  process.argv.slice(2);
if (!worldPath || !countriesPath || !capitalsAllPath || !capitalsSovereignPath || !wpiPath || !placesPath || !coastPath || !outPath) {
  console.error('usage: build_strategic_sites.js world.json countries.json capitals_all.json capitals_sovereign.json wpi.csv places.geojson coastline.geojson out.json');
  process.exit(1);
}

const world = JSON.parse(fs.readFileSync(worldPath, 'utf8'));
const countries = JSON.parse(fs.readFileSync(countriesPath, 'utf8'));
const capitalsAll = JSON.parse(fs.readFileSync(capitalsAllPath, 'utf8'));
const capitalsSovereign = JSON.parse(fs.readFileSync(capitalsSovereignPath, 'utf8'));
const places = JSON.parse(fs.readFileSync(placesPath, 'utf8'));
const coastline = JSON.parse(fs.readFileSync(coastPath, 'utf8'));
const wpiRaw = fs.readFileSync(wpiPath, 'utf8');

const regions = world.regions;
const mapCountries = world.countries;

function project(lon, lat) {
  const rad = (Number(lat) * Math.PI) / 180;
  return {
    x: (Number(lon) + 180) / 360,
    y: (1 - Math.log(Math.tan(Math.PI / 4 + rad / 2)) / Math.PI) / 2,
  };
}

function unproject(x, y) {
  return {
    lon: x * 360 - 180,
    lat: (Math.atan(Math.sinh(Math.PI * (1 - 2 * y))) * 180) / Math.PI,
  };
}

function ringArea(ring) {
  let area = 0;
  for (let i = 0; i < ring.length; i += 2) {
    const x1 = ring[i];
    const y1 = ring[i + 1];
    const j = (i + 2) % ring.length;
    const x2 = ring[j];
    const y2 = ring[j + 1];
    area += x1 * y2 - x2 * y1;
  }
  return Math.abs(area) / 2;
}

function pointInRing(x, y, ring) {
  let inside = false;
  for (let i = 0, j = ring.length - 2; i < ring.length; j = i, i += 2) {
    const xi = ring[i];
    const yi = ring[i + 1];
    const xj = ring[j];
    const yj = ring[j + 1];
    const intersect = yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi;
    if (intersect) inside = !inside;
  }
  return inside;
}

function pointInRegion(region, x, y) {
  for (const shift of [0, 1, -1]) {
    let inside = false;
    for (const ring of region.rings) {
      if (pointInRing(x + shift, y, ring)) inside = !inside;
    }
    if (inside) return true;
  }
  return false;
}

const regionInfo = regions.map((region, index) => {
  let area = 0;
  for (const ring of region.rings) area += ringArea(ring);
  const [minX, minY, maxX, maxY] = region.bbox;
  return {
    index,
    region,
    area,
    minX,
    minY,
    maxX,
    maxY,
    centroidX: region.centroid[0],
    centroidY: region.centroid[1],
  };
});

const byCountry = new Map();
for (const info of regionInfo) {
  const id = info.region.country;
  if (!byCountry.has(id)) byCountry.set(id, []);
  byCountry.get(id).push(info);
}

function findRegion(countryId, lon, lat) {
  const { x, y } = project(lon, lat);
  let best = null;
  let bestArea = Infinity;
  for (const info of byCountry.get(countryId) || []) {
    if (x < info.minX || x > info.maxX || y < info.minY || y > info.maxY) continue;
    if (!pointInRegion(info.region, x, y)) continue;
    const area = info.area;
    if (area < bestArea) {
      best = info;
      bestArea = area;
    }
  }
  if (best) return best;
  // Упрощённая геометрия иногда выносит столицу за контур: берём
  // ближайший центр региона внутри той же страны.
  let nearest = null;
  let nearestDist = Infinity;
  for (const info of byCountry.get(countryId) || []) {
    const dx = info.centroidX - x;
    const dy = info.centroidY - y;
    const dist = dx * dx + dy * dy;
    if (dist < nearestDist) {
      nearestDist = dist;
      nearest = info;
    }
  }
  return nearest;
}

// --- coastline grid -------------------------------------------------------
const COAST_CELL = 0.0005;
const coastCells = new Set();
function addCoastPoint(x, y) {
  const gx = Math.floor(x / COAST_CELL);
  const gy = Math.floor(y / COAST_CELL);
  coastCells.add(`${gx}:${gy}`);
}
function addCoastCoordinates(coords) {
  for (const [lon, lat] of coords) {
    const { x, y } = project(lon, lat);
    addCoastPoint(x, y);
  }
}
for (const feature of coastline.features || []) {
  const geom = feature.geometry;
  if (!geom) continue;
  if (geom.type === 'LineString') addCoastCoordinates(geom.coordinates);
  if (geom.type === 'MultiLineString') {
    for (const line of geom.coordinates) addCoastCoordinates(line);
  }
}
function nearCoast(x, y) {
  const gx = Math.floor(x / COAST_CELL);
  const gy = Math.floor(y / COAST_CELL);
  for (let dy = -1; dy <= 1; dy += 1) {
    for (let dx = -1; dx <= 1; dx += 1) {
      if (coastCells.has(`${gx + dx}:${gy + dy}`)) return true;
    }
  }
  return false;
}
function regionIsCoastal(info) {
  const ring = info.region.rings[0] || [];
  const step = Math.max(2, Math.floor(ring.length / 60));
  for (let i = 0; i < ring.length; i += step) {
    if (nearCoast(ring[i], ring[i + 1])) return true;
  }
  return false;
}

// --- terrain --------------------------------------------------------------
// Приближённые пояса: горы, пустыни, джунгли. Этого достаточно, чтобы
// убрать «пустыню в Сибири» и «джунгли в Европе», не таща в APK DEM.
const terrainAreas = [
  // mountains
  { t: 'mountains', minLat: 27, maxLat: 36, minLon: 72, maxLon: 98 },
  { t: 'mountains', minLat: 28, maxLat: 38, minLon: 78, maxLon: 100 },
  { t: 'mountains', minLat: -55, maxLat: 12, minLon: -82, maxLon: -63 },
  { t: 'mountains', minLat: 32, maxLat: 60, minLon: -125, maxLon: -105 },
  { t: 'mountains', minLat: 44, maxLat: 48, minLon: 5, maxLon: 16 },
  { t: 'mountains', minLat: 42, maxLat: 44, minLon: -2, maxLon: 3 },
  { t: 'mountains', minLat: 44, maxLat: 49, minLon: 17, maxLon: 27 },
  { t: 'mountains', minLat: 40, maxLat: 44, minLon: 40, maxLon: 50 },
  { t: 'mountains', minLat: 50, maxLat: 68, minLon: 55, maxLon: 65 },
  { t: 'mountains', minLat: 30, maxLat: 36, minLon: -10, maxLon: 10 },
  { t: 'mountains', minLat: 27, maxLat: 38, minLon: 44, maxLon: 55 },
  { t: 'mountains', minLat: 33, maxLat: 38, minLon: 65, maxLon: 75 },
  { t: 'mountains', minLat: 40, maxLat: 45, minLon: 70, maxLon: 85 },
  { t: 'mountains', minLat: 45, maxLat: 52, minLon: 85, maxLon: 95 },
  { t: 'mountains', minLat: 5, maxLat: 15, minLon: 35, maxLon: 40 },
  { t: 'mountains', minLat: -33, maxLat: -25, minLon: 27, maxLon: 31 },
  { t: 'mountains', minLat: -38, maxLat: -15, minLon: 145, maxLon: 152 },
  { t: 'mountains', minLat: 35, maxLat: 38, minLon: 137, maxLon: 139 },
  { t: 'mountains', minLat: 36, maxLat: 42, minLon: 26, maxLon: 45 },
  // deserts
  { t: 'desert', minLat: 15, maxLat: 30, minLon: -15, maxLon: 35 },
  { t: 'desert', minLat: 15, maxLat: 30, minLon: 35, maxLon: 55 },
  { t: 'desert', minLat: 40, maxLat: 48, minLon: 90, maxLon: 110 },
  { t: 'desert', minLat: 37, maxLat: 42, minLon: 75, maxLon: 90 },
  { t: 'desert', minLat: -30, maxLat: -18, minLon: 12, maxLon: 25 },
  { t: 'desert', minLat: -30, maxLat: -18, minLon: -72, maxLon: -68 },
  { t: 'desert', minLat: -30, maxLat: -20, minLon: 120, maxLon: 145 },
  { t: 'desert', minLat: 24, maxLat: 30, minLon: 68, maxLon: 75 },
  { t: 'desert', minLat: 38, maxLat: 42, minLon: 55, maxLon: 65 },
  // jungle
  { t: 'jungle', minLat: -15, maxLat: 5, minLon: -75, maxLon: -45 },
  { t: 'jungle', minLat: -5, maxLat: 5, minLon: 10, maxLon: 30 },
  { t: 'jungle', minLat: -10, maxLat: 10, minLon: 95, maxLon: 140 },
  { t: 'jungle', minLat: -10, maxLat: -2, minLon: 130, maxLon: 150 },
  // hills
  { t: 'hills', minLat: 33, maxLat: 45, minLon: -85, maxLon: -75 },
  { t: 'hills', minLat: 12, maxLat: 22, minLon: 73, maxLon: 80 },
  { t: 'hills', minLat: 50, maxLat: 57, minLon: 32, maxLon: 45 },
  { t: 'hills', minLat: 48, maxLat: 52, minLon: 8, maxLon: 20 },
  { t: 'hills', minLat: 45, maxLat: 55, minLon: 60, maxLon: 80 },
  { t: 'hills', minLat: 52, maxLat: 58, minLon: -10, maxLon: -2 },
  { t: 'hills', minLat: 35, maxLat: 42, minLon: 19, maxLon: 26 },
  { t: 'hills', minLat: 35, maxLat: 39, minLon: 126, maxLon: 129.5 },
  // boreal forest / taiga
  { t: 'forest', minLat: 50, maxLat: 66, minLon: 20, maxLon: 140 },
  { t: 'forest', minLat: 45, maxLat: 62, minLon: -125, maxLon: -60 },
  // tundra
  { t: 'tundra', minLat: 63, maxLat: 82, minLon: -140, maxLon: 180 },
];
function terrainAt(lat, lon) {
  // Порядок важен: горы и джунгли важнее пустынь, пустыни важнее лесов.
  for (const area of terrainAreas) {
    if (lat >= area.minLat && lat <= area.maxLat && lon >= area.minLon && lon <= area.maxLon) {
      return area.t;
    }
  }
  if (Math.abs(lat) > 66) return 'tundra';
  return 'plains';
}

// --- capitals -------------------------------------------------------------
const iso2ByIso3 = new Map();
const aliasToIso2 = new Map();
function normalizeName(value) {
  return String(value || '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]/g, '');
}
for (const country of countries) {
  const iso3 = country.cca3;
  const iso2 = country.cca2;
  iso2ByIso3.set(iso3, iso2);
  for (const name of [
    country.name?.common,
    country.name?.official,
    ...(country.altSpellings || []),
  ]) {
    if (name) aliasToIso2.set(normalizeName(name), iso2);
  }
}
const capitalByIso2 = new Map();
function validCoord(lat, lon) {
  return Number.isFinite(Number(lat)) &&
    Number.isFinite(Number(lon)) &&
    Math.abs(Number(lat)) <= 90 &&
    Math.abs(Number(lon)) <= 180 &&
    !(Number(lat) === 0 && Number(lon) === 0);
}
const capitalAllList = Array.isArray(capitalsAll)
  ? capitalsAll
  : Object.values(capitalsAll);
for (const item of capitalAllList) {
  if (!item.code || item.capital === 'N/A') continue;
  if (!validCoord(item.latitude, item.longitude)) continue;
  capitalByIso2.set(item.code, item);
}
const capitalSovereignList = Array.isArray(capitalsSovereign)
  ? capitalsSovereign
  : Object.values(capitalsSovereign);
for (const item of capitalSovereignList) {
  const iso2 = item.id || item.code;
  if (!iso2 || !item.capital || item.capital === 'N/A') continue;
  if (!validCoord(item.lat, item.lng)) continue;
  capitalByIso2.set(iso2, {
    code: iso2,
    capital: item.capital,
    latitude: item.lat,
    longitude: item.lng,
  });
}

const capitalOut = {};
const regionProfiles = {};
for (const region of regions) {
  regionProfiles[region.id] = {
    populationWeight: 0,
    gdpWeight: 0,
    urbanization: 0,
    terrain: 'plains',
    isCoastal: false,
    isCapital: false,
    isPort: false,
    cityName: '',
    cityPopulation: 0,
  };
}

for (const [countryId, meta] of Object.entries(mapCountries)) {
  if (!meta) continue;
  const iso2 = iso2ByIso3.get(countryId);
  const cap = iso2 ? capitalByIso2.get(iso2) : null;
  const lat = cap ? Number(cap.latitude) : null;
  const lon = cap ? Number(cap.longitude) : null;
  const label = meta.label || meta.centroid;
  const useLat = lat != null ? lat : null;
  const useLon = lon != null ? lon : null;
  let info = null;
  if (useLat != null && useLon != null) info = findRegion(countryId, useLon, useLat);
  if (!info && label) {
    const p = { x: label[0], y: label[1] };
    const inv = unproject(p.x, p.y);
    info = findRegion(countryId, inv.lon, inv.lat);
  }
  if (!info) {
    const list = byCountry.get(countryId) || [];
    info = list[0] || null;
  }
  if (!info) continue;
  const name = cap ? cap.capital : (meta.nameRu || meta.nameEn || countryId);
  capitalOut[countryId] = {
    name,
    lat: useLat != null ? useLat : unproject(info.centroidX, info.centroidY).lat,
    lon: useLon != null ? useLon : unproject(info.centroidX, info.centroidY).lon,
    regionId: info.region.id,
  };
  regionProfiles[info.region.id].isCapital = true;
  regionProfiles[info.region.id].cityName = name;
  regionProfiles[info.region.id].cityPopulation = Math.max(
    regionProfiles[info.region.id].cityPopulation,
    500000,
  );
}

// --- ports ----------------------------------------------------------------
function parseCsv(text) {
  const rows = [];
  let row = [];
  let field = '';
  let quoted = false;
  for (let i = 0; i < text.length; i += 1) {
    const ch = text[i];
    if (quoted) {
      if (ch === '"') {
        if (text[i + 1] === '"') {
          field += '"';
          i += 1;
        } else {
          quoted = false;
        }
      } else {
        field += ch;
      }
    } else if (ch === '"') {
      quoted = true;
    } else if (ch === ',') {
      row.push(field);
      field = '';
    } else if (ch === '\n') {
      row.push(field);
      rows.push(row);
      row = [];
      field = '';
    } else if (ch !== '\r') {
      field += ch;
    }
  }
  if (field.length || row.length) {
    row.push(field);
    rows.push(row);
  }
  return rows;
}

const wpiRows = parseCsv(wpiRaw);
const header = wpiRows[0];
const col = (name) => header.indexOf(name);
const iName = col('Main Port Name');
const iLocode = col('UN/LOCODE');
const iCountry = col('Country Code');
const iSize = col('Harbor Size');
const iLat = col('Latitude');
const iLon = col('Longitude');
const sizeRank = { Large: 4, Medium: 3, Small: 2, 'Very Small': 1 };
const portsByCountry = new Map();
for (let r = 1; r < wpiRows.length; r += 1) {
  const row = wpiRows[r];
  if (!row || row.length < header.length) continue;
  const locode = (row[iLocode] || '').trim().toUpperCase();
  let iso2 = locode.length >= 2 ? locode.slice(0, 2) : '';
  if (!iso2) {
    const byName = aliasToIso2.get(normalizeName(row[iCountry]));
    if (byName) iso2 = byName;
  }
  if (!iso2) continue;
  const iso3 = [...iso2ByIso3.entries()].find(([, value]) => value === iso2)?.[0];
  if (!iso3 || !mapCountries[iso3]) continue;
  const meta = mapCountries[iso3];
  const country = countries.find((item) => item.cca3 === iso3);
  if (country && country.landlocked) continue;
  const lat = Number(row[iLat]);
  const lon = Number(row[iLon]);
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) continue;
  const info = findRegion(iso3, lon, lat);
  if (!info) continue;
  const size = (row[iSize] || '').trim();
  const port = {
    name: (row[iName] || '').trim(),
    lat,
    lon,
    regionId: info.region.id,
    size,
  };
  if (!portsByCountry.has(iso3)) portsByCountry.set(iso3, []);
  portsByCountry.get(iso3).push(port);
}

const portsOut = {};
for (const [countryId, list] of portsByCountry.entries()) {
  const sorted = list.sort((a, b) => {
    const bySize = (sizeRank[b.size] || 0) - (sizeRank[a.size] || 0);
    if (bySize !== 0) return bySize;
    return a.name.localeCompare(b.name);
  });
  const unique = [];
  const seen = new Set();
  for (const port of sorted) {
    if (seen.has(port.regionId)) continue;
    seen.add(port.regionId);
    unique.push(port);
    if (unique.length >= 5) break;
  }
  const useful = unique.filter((port) => (sizeRank[port.size] || 0) >= 2);
  const chosen = useful.length ? useful : unique.slice(0, 2);
  if (!chosen.length) continue;
  portsOut[countryId] = chosen;
  for (const port of chosen) {
    const profile = regionProfiles[port.regionId];
    profile.isPort = true;
    profile.isCoastal = true;
    profile.cityName = profile.cityName || port.name;
    profile.cityPopulation = Math.max(profile.cityPopulation, 100000);
  }
}

// --- coastal regions ------------------------------------------------------
for (const info of regionInfo) {
  const profile = regionProfiles[info.region.id];
  if (profile.isPort) {
    profile.isCoastal = true;
    continue;
  }
  profile.isCoastal = regionIsCoastal(info);
}

// --- cities / weights -----------------------------------------------------
const cityByRegion = new Map();
for (const feature of places.features || []) {
  const p = feature.properties || {};
  const iso3 = p.ADM0_A3;
  if (!iso3 || !mapCountries[iso3]) continue;
  const lon = Number(p.LONGITUDE);
  const lat = Number(p.LATITUDE);
  const pop = Number(p.POP_MAX) || 0;
  if (!Number.isFinite(lon) || !Number.isFinite(lat) || pop <= 0) continue;
  const info = findRegion(iso3, lon, lat);
  if (!info) continue;
  const current = cityByRegion.get(info.region.id) || { pop: 0, name: '' };
  current.pop += pop;
  if (pop > (current.maxPop || 0)) {
    current.maxPop = pop;
    current.name = p.NAME_RU || p.NAME || p.NAMEASCII || '';
  }
  cityByRegion.set(info.region.id, current);
}

for (const info of regionInfo) {
  const region = info.region;
  const profile = regionProfiles[region.id];
  const city = cityByRegion.get(region.id);
  const latLon = unproject(info.centroidX, info.centroidY);
  profile.terrain = profile.isCapital ? 'urban' : terrainAt(latLon.lat, latLon.lon);
  const area = Math.max(0.000001, Math.min(info.area, 0.02));
  const cityPop = city ? city.pop : 0;
  const cityMaxPop = city ? (city.maxPop || 0) : 0;
  const cityName = city && city.name ? city.name : profile.cityName;
  const cityPopulation = Math.max(profile.cityPopulation, cityMaxPop);
  profile.cityName = cityName || '';
  profile.cityPopulation = cityPopulation;
  profile.populationWeight = cityPop + area * 3000000;
  profile.urbanization = Math.min(
    0.98,
    Math.max(0.02, cityPop / (cityPop + area * 10000000)),
  );
  const strategic = 1 +
    profile.urbanization * 6 +
    (profile.isCapital ? 1.2 : 0) +
    (profile.isPort ? 0.3 : 0);
  profile.gdpWeight = profile.populationWeight * strategic;
}

fs.writeFileSync(
  outPath,
  JSON.stringify({
    version: 1,
    generatedAt: new Date().toISOString(),
    capitals: capitalOut,
    ports: portsOut,
    regions: regionProfiles,
  }),
);

const capitalCount = Object.keys(capitalOut).length;
const portCountries = Object.keys(portsOut).length;
const portCount = Object.values(portsOut).reduce((sum, list) => sum + list.length, 0);
const coastalCount = Object.values(regionProfiles).filter((item) => item.isCoastal).length;
console.log(
  `strategic sites: ${capitalCount} capitals, ${portCountries} port countries / ${portCount} ports, ${coastalCount} coastal regions`,
);

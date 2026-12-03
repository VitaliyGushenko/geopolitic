#!/usr/bin/env node
/**
 * Собирает компактный world.json из Natural Earth ADM1 (TopoJSON)
 * и ADM0 (GeoJSON). Координаты проецируются в Web Mercator и
 * нормализуются в 0..1, чтобы Flutter рисовал карту без GIS-библиотек.
 *
 * Запуск:
 *   node build_map.js <adm1.topojson> <adm0.geojson> <out.json>
 */

const fs = require('fs');
const topojson = require('topojson-client');

const [, , topoPath, admin0Path, outPath] = process.argv;

if (!topoPath || !admin0Path || !outPath) {
  console.error('Usage: node build_map.js <adm1.topojson> <adm0.geojson> <out.json>');
  process.exit(1);
}

const topo = JSON.parse(fs.readFileSync(topoPath, 'utf8'));
const objectName = Object.keys(topo.objects)[0];
const object = topo.objects[objectName];
const featureCollection = topojson.feature(topo, object);
const rawNeighbors = topojson.neighbors(object.geometries);

const admin0 = JSON.parse(fs.readFileSync(admin0Path, 'utf8'));

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

/** lon/lat -> нормализованные координаты Web Mercator (0..1). */
function project([lon, lat]) {
  const safeLat = clamp(Number(lat), -85.05112878, 85.05112878);
  const x = (Number(lon) + 180) / 360;
  const rad = (safeLat * Math.PI) / 180;
  const y = (1 - Math.log(Math.tan(Math.PI / 4 + rad / 2)) / Math.PI) / 2;
  return [clamp(x, 0, 1), clamp(y, 0, 1)];
}

function round(value) {
  return Math.round(value * 1e6) / 1e6;
}

/** Возвращает плоские кольца: [[x1,y1,x2,y2,...], ...]. */
/**
 * Разрывает кольцо на границе ±180°, иначе линия соединения через весь мир
 * рисует гигантскую полосу. Части остаются самостоятельными контурами.
 */
function splitAtAntimeridian(flat) {
  const segments = [];
  let current = [];
  for (let index = 0; index < flat.length; index += 2) {
    const x = flat[index];
    const y = flat[index + 1];
    if (current.length > 0) {
      const previousX = current[current.length - 2];
      if (Math.abs(x - previousX) > 0.5) {
        if (current.length >= 8) segments.push(current);
        current = [];
      }
    }
    current.push(x, y);
  }
  if (current.length >= 8) segments.push(current);
  return segments;
}

function geometryRings(geometry) {
  if (!geometry) return [];
  const polygons =
    geometry.type === 'Polygon'
      ? [geometry.coordinates]
      : geometry.type === 'MultiPolygon'
        ? geometry.coordinates
        : [];

  const rings = [];
  for (const polygon of polygons) {
    for (const ring of polygon) {
      if (!Array.isArray(ring) || ring.length < 4) continue;
      const flat = [];
      for (const coordinate of ring) {
        if (!Array.isArray(coordinate) || coordinate.length < 2) continue;
        const [x, y] = project(coordinate);
        flat.push(round(x), round(y));
      }
      rings.push(...splitAtAntimeridian(flat));
    }
  }
  return rings;
}

function boundsOf(rings) {
  let minX = Infinity;
  let minY = Infinity;
  let maxX = -Infinity;
  let maxY = -Infinity;
  for (const ring of rings) {
    for (let index = 0; index < ring.length; index += 2) {
      const x = ring[index];
      const y = ring[index + 1];
      if (x < minX) minX = x;
      if (y < minY) minY = y;
      if (x > maxX) maxX = x;
      if (y > maxY) maxY = y;
    }
  }
  if (!Number.isFinite(minX)) return null;
  return [round(minX), round(minY), round(maxX), round(maxY)];
}

function centroidOf(bounds) {
  return [round((bounds[0] + bounds[2]) / 2), round((bounds[1] + bounds[3]) / 2)];
}

function slug(value, fallback) {
  const slugged = String(value || '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
  return slugged || fallback;
}

// --- Страны из ADM0 ---------------------------------------------------------

const countryMeta = {};
for (const feature of admin0.features || []) {
  const properties = feature.properties || {};
  const code = properties.ADM0_A3 || properties.ISO_A3 || properties.SOV_A3;
  if (!code || code === '-99') continue;
  countryMeta[code] = {
    nameRu: properties.NAME_RU || properties.NAME || code,
    nameEn: properties.NAME_EN || properties.NAME || code,
    continent: properties.CONTINENT || '',
    population: Number(properties.POP_EST) || 0,
    gdp: Number(properties.GDP_MD || properties.GDP_MD_EST) || 0,
    labelLon: Number(properties.LABEL_X),
    labelLat: Number(properties.LABEL_Y),
    sovereign:
      !properties.SOVEREIGNT ||
      properties.SOVEREIGNT === properties.ADMIN ||
      properties.SOVEREIGNT === properties.NAME,
  };
}

// --- Регионы ADM1 -----------------------------------------------------------

const regions = [];
const countries = {};
const usedIds = new Set();
const newIndexByOld = new Map();

const sourceFeatures = featureCollection.features || [];

for (let oldIndex = 0; oldIndex < sourceFeatures.length; oldIndex += 1) {
  const feature = sourceFeatures[oldIndex];
  const properties = feature.properties || {};
  const country =
    properties.adm0_a3 || properties.ADM0_A3 || properties.sov_a3 || properties.SOV_A3;

  if (!country || country === '-99' || country === 'ATA') continue;

  const rings = geometryRings(feature.geometry);
  if (rings.length === 0) continue;

  const bounds = boundsOf(rings);
  if (!bounds) continue;
  // Совсем крошечные обломки не нужны на карте 0.1.
  if (bounds[2] - bounds[0] < 0.00002 && bounds[3] - bounds[1] < 0.00002) continue;

  const name =
    properties.name_ru || properties.name || properties.NAME || properties.NAME_RU || 'Регион';
  let id =
    properties.iso_3166_2 && properties.iso_3166_2 !== '-99'
      ? properties.iso_3166_2
      : `${country}-${slug(name, String(oldIndex))}`;

  if (usedIds.has(id)) id = `${id}-${oldIndex}`;
  usedIds.add(id);

  const newIndex = regions.length;
  newIndexByOld.set(oldIndex, newIndex);

  regions.push({
    id,
    country,
    name,
    rings,
    bbox: bounds,
    centroid: centroidOf(bounds),
    neighbors: [],
  });

  if (!countries[country]) {
    const meta = countryMeta[country] || {};
    const hasLabel = Number.isFinite(meta.labelLon) && Number.isFinite(meta.labelLat);
    countries[country] = {
      id: country,
      nameRu: meta.nameRu || properties.admin || country,
      nameEn: meta.nameEn || properties.admin || country,
      continent: meta.continent || '',
      population: meta.population || 0,
      gdp: meta.gdp || 0,
      sovereign: meta.sovereign !== false,
      label: hasLabel ? project([meta.labelLon, meta.labelLat]) : null,
      regions: 0,
      rings: [],
      bbox: null,
      centroid: null,
    };
  }
  countries[country].regions += 1;
}

// --- Соседство --------------------------------------------------------------

for (let oldIndex = 0; oldIndex < sourceFeatures.length; oldIndex += 1) {
  const newIndex = newIndexByOld.get(oldIndex);
  if (newIndex === undefined) continue;
  const neighbors = [];
  for (const neighborOldIndex of rawNeighbors[oldIndex] || []) {
    const neighborNewIndex = newIndexByOld.get(neighborOldIndex);
    if (neighborNewIndex !== undefined) neighbors.push(neighborNewIndex);
  }
  regions[newIndex].neighbors = neighbors;
}

// --- Объединённые контуры стран --------------------------------------------

const geometriesByCountry = new Map();
for (let index = 0; index < object.geometries.length; index += 1) {
  if (!newIndexByOld.has(index)) continue;
  const country = regions[newIndexByOld.get(index)].country;
  if (!geometriesByCountry.has(country)) geometriesByCountry.set(country, []);
  geometriesByCountry.get(country).push(object.geometries[index]);
}

for (const [country, geometries] of geometriesByCountry) {
  try {
    const merged = topojson.merge(topo, geometries);
    const rings = geometryRings(merged);
    const bounds = boundsOf(rings);
    if (bounds) {
      countries[country].rings = rings;
      countries[country].bbox = bounds;
      countries[country].centroid = centroidOf(bounds);
    }
  } catch (error) {
    console.warn(`Не удалось объединить ${country}: ${error.message}`);
    const fallbackRings = [];
    for (const region of regions) {
      if (region.country === country) fallbackRings.push(...region.rings);
    }
    const bounds = boundsOf(fallbackRings);
    if (bounds) {
      countries[country].rings = fallbackRings;
      countries[country].bbox = bounds;
      countries[country].centroid = centroidOf(bounds);
    }
  }
}

for (const country of Object.values(countries)) {
  if (!country.label) country.label = country.centroid || [0.5, 0.5];
}

// --- Общие границы и валидация ---------------------------------------------

let minX = Infinity;
let minY = Infinity;
let maxX = -Infinity;
let maxY = -Infinity;
for (const region of regions) {
  minX = Math.min(minX, region.bbox[0]);
  minY = Math.min(minY, region.bbox[1]);
  maxX = Math.max(maxX, region.bbox[2]);
  maxY = Math.max(maxY, region.bbox[3]);

  for (const neighbor of region.neighbors) {
    if (!Number.isInteger(neighbor) || neighbor < 0 || neighbor >= regions.length) {
      throw new Error(`Некорректный сосед ${neighbor} у региона ${region.id}`);
    }
  }
}

if (regions.length === 0) {
  throw new Error('Не получилось ни одного региона');
}

const output = {
  version: 1,
  projection: 'web-mercator',
  bounds: [round(minX), round(minY), round(maxX), round(maxY)],
  countries,
  regions,
};

fs.mkdirSync(require('path').dirname(outPath), { recursive: true });
fs.writeFileSync(outPath, JSON.stringify(output));

const sizeMb = fs.statSync(outPath).size / (1024 * 1024);
console.log(
  `Готово: ${regions.length} регионов, ${Object.keys(countries).length} стран, ` +
    `${sizeMb.toFixed(2)} МБ -> ${outPath}`,
);

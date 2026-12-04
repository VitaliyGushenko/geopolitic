const fs = require('fs/promises');
const path = require('path');

const root = path.resolve(__dirname, '..', '..');
const mapPath = path.join(root, 'assets', 'map', 'world.json');
const outDir = path.join(root, 'assets', 'flags');

// Страны карты используют ISO3-подобные коды. Для стандартных берём ISO2
// из открытого набора, для остальных — ближайший флаг.
const special = {
  ESB: 'gb', // Dhekelia Cantonment
  PSX: 'ps', // Palestine
  SDS: 'ss', // South Sudan
  SOL: 'so', // Somaliland
  SAH: 'eh', // Western Sahara
  KOS: 'xk', // Kosovo
  USG: 'us', // Guantanamo Bay
  CYN: 'tr', // Northern Cyprus
  KAS: 'in', // Siachen Glacier
  KAB: 'kz', // Baikonur
  WSB: 'gb', // Akrotiri
  ALD: 'ax', // Åland
  IOA: 'au', // Australian Indian Ocean Territories
  CSI: 'au', // Coral Sea Islands
  PGA: 'um', // Wake Island
  CLP: 'fr', // Clipperton Island
  ATC: 'au', // Ashmore and Cartier Islands
};

async function fetchBytes(url) {
  const response = await fetch(url);
  if (!response.ok) throw new Error(`${response.status} ${url}`);
  return Buffer.from(await response.arrayBuffer());
}

async function main() {
  const world = JSON.parse(await fs.readFile(mapPath, 'utf8'));
  const iso = await (
    await fetch(
      'https://raw.githubusercontent.com/lukes/ISO-3166-Countries-with-Regional-Codes/master/all/all.json',
    )
  ).json();
  const iso2 = {};
  for (const item of iso) iso2[item['alpha-3']] = item['alpha-2'].toLowerCase();

  await fs.mkdir(outDir, { recursive: true });

  const failures = [];
  const ids = Object.keys(world.countries).sort();
  for (const id of ids) {
    const code = special[id] ?? iso2[id];
    if (!code) {
      failures.push(`${id}: no ISO2 mapping`);
      continue;
    }
    try {
      const bytes = await fetchBytes(`https://flagcdn.com/w80/${code}.png`);
      await fs.writeFile(path.join(outDir, `${id}.png`), bytes);
    } catch (error) {
      failures.push(`${id} (${code}): ${error.message}`);
    }
  }

  console.log(`flags: ${ids.length - failures.length}/${ids.length}`);
  if (failures.length > 0) {
    console.log(failures.join('\n'));
    process.exitCode = 1;
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});

// Собирает стартовые профили стран из открытых данных Всемирного банка
// (World Development Indicators / Worldwide Governance Indicators).
//
// Запуск: node tool/map/build_country_profiles.js
// Результат: assets/map/country_profiles.json
//
// Скрипт не требует токенов. Для стран без данных используются прозрачные
// fallback-формулы от ВВП на душу и небольшого детерминированного разброса.

const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '../..');
const world = JSON.parse(
  fs.readFileSync(path.join(ROOT, 'assets/map/world.json'), 'utf8'),
);
const countries = Array.isArray(world.countries)
  ? world.countries
  : Object.values(world.countries);

const WB_BASE = 'https://api.worldbank.org/v2/country/all/indicator';
const INDICATORS = {
  militaryGdp: 'MS.MIL.XPND.GD.ZS',
  armedForces: 'MS.MIL.TOTL.P1',
  taxRevenue: 'GC.TAX.TOTL.GD.ZS',
  socialContrib: 'GC.TAX.SOCL.GD.ZS',
  health: 'SH.XPD.CHEX.GD.ZS',
  education: 'SE.XPD.TOTL.GD.ZS',
  research: 'GB.XPD.RSDV.GD.ZS',
  debt: 'GC.DEBT.TOTL',
  corruptionControl: 'CC.EST',
  govEffectiveness: 'GE.EST',
  politicalStability: 'PV.EST',
  unemployment: 'SL.UEM.TOTL.ZS',
};

// Коды стран карты, отличающиеся от кодов Всемирного банка.
const WB_ALIASES = {
  KOS: 'XKX',
  PSX: 'PSE',
  SDS: 'SSD',
};

// Долг общего правительства (% ВВП), ориентиры МВФ/национальных минфинов
// на 2023–2024 гг. Используется там, где открытый API не отдаёт ряд.
const DEBT_OVERRIDES = {
  JPN: 2.50, GRC: 1.60, ITA: 1.37, USA: 1.23, FRA: 1.10, ESP: 1.05,
  GBR: 1.00, CAN: 1.07, IND: 0.82, BRA: 0.87, CHN: 0.84, DEU: 0.63,
  RUS: 0.20, SAU: 0.30, NOR: 0.45, KOR: 0.55, AUS: 0.57, ISR: 0.62,
  TUR: 0.30, ARG: 0.90, MEX: 0.53, IDN: 0.39, ZAF: 0.74, EGY: 0.96,
  UKR: 0.90, POL: 0.50, NLD: 0.46, BEL: 1.05, PRT: 1.00, IRL: 0.43,
  CHE: 0.38, SWE: 0.32, AUT: 0.78, DNK: 0.30, FIN: 0.77, CZE: 0.44,
  HUN: 0.74, ROU: 0.50, PAK: 0.75, NGA: 0.47, ARE: 0.30, QAT: 0.45,
  KWT: 0.05, SGP: 1.70, TWN: 0.30, THA: 0.62, VNM: 0.37, PHL: 0.57,
  MYS: 0.65, NZL: 0.43, CHL: 0.40, COL: 0.55, PER: 0.33, KAZ: 0.24,
  IRN: 0.35, PRK: 0.40,
};

// Ручные поправки там, где международные ряды искажены или отсутствуют.
const OVERRIDES = {
  PRK: { militaryShare: 0.10, taxRate: 0.20 },
  TWN: { militaryShare: 0.026, taxRate: 0.21, government: 'democracy' },
  SGP: { government: 'hybrid' },
  RUS: { militaryShare: 0.068 },
};

const DEMOCRACIES = new Set([
  'USA', 'CAN', 'GBR', 'FRA', 'DEU', 'ITA', 'ESP', 'PRT', 'NLD', 'BEL',
  'LUX', 'DNK', 'NOR', 'ISL', 'SWE', 'FIN', 'IRL', 'AUT', 'CHE', 'JPN',
  'KOR', 'AUS', 'NZL', 'IND', 'BRA', 'ARG', 'CHL', 'URY', 'ZAF', 'ISR',
  'TWN', 'CZE', 'POL', 'EST', 'LVA', 'LTU', 'SVN', 'HRV', 'GRC', 'BGR',
  'ROU', 'SVK', 'MNG', 'MDA', 'GEO', 'BWA', 'MUS', 'CRI', 'PAN', 'JAM',
  'TTO', 'SUR', 'BLZ', 'NAM', 'LSO', 'MLT', 'CYP', 'CPV', 'STP', 'PLW',
  'FSM', 'MHL', 'NRU', 'SLB', 'WSM', 'TON', 'TUV', 'VUT', 'KIR', 'BRB',
  'BHS', 'ATG', 'DMA', 'GRD', 'LCA', 'VCT', 'KNA', 'BHS',
]);

const AUTHORITARIAN = new Set([
  'RUS', 'CHN', 'PRK', 'IRN', 'SAU', 'ARE', 'QAT', 'KWT', 'BHR', 'OMN',
  'BLR', 'VEN', 'CUB', 'SYR', 'TKM', 'UZB', 'TJK', 'AZE', 'ERI', 'MMR',
  'AFG', 'KHM', 'LAO', 'VNM', 'NIC', 'TCD', 'CMR', 'DJI', 'EGY', 'SWZ',
  'IRQ', 'LBY', 'SDN', 'SDS', 'THA', 'TUR', 'HUN', 'HTI', 'MLI', 'BFA',
  'NER', 'GIN', 'GAB', 'GNQ', 'BDI', 'RWA', 'UGA', 'SOM', 'SOL', 'ETH',
]);

function hash(text) {
  let h = 2166136261;
  for (let i = 0; i < text.length; i++) {
    h ^= text.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return ((h >>> 0) % 10000) / 10000;
}

function clamp(value, min, max) {
  return Math.max(min, Math.min(max, value));
}

function round(value, digits = 4) {
  const k = 10 ** digits;
  return Math.round(value * k) / k;
}

async function fetchIndicator(code) {
  const result = new Map();
  for (let attempt = 1; attempt <= 3; attempt++) {
    try {
      const url =
        `${WB_BASE}/${code}?format=json&per_page=20000&date=2012:2024`;
      const response = await fetch(url);
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const json = await response.json();
      const rows = Array.isArray(json) && Array.isArray(json[1])
        ? json[1]
        : [];
      for (const row of rows) {
        if (row.value == null) continue;
        const iso = row.countryiso3code;
        if (!iso) continue;
        const year = Number(row.date) || 0;
        const current = result.get(iso);
        if (!current || year > current.year) {
          result.set(iso, { value: Number(row.value), year });
        }
      }
      return result;
    } catch (error) {
      if (attempt === 3) {
        console.warn(`Не удалось загрузить ${code}: ${error.message}`);
        return result;
      }
    }
  }
  return result;
}

async function fetchImfDebt() {
  const result = new Map();
  try {
    const response = await fetch(
      'https://www.imf.org/external/datamapper/api/v1/GGXWDG_NP_GDP',
    );
    if (!response.ok) return result;
    const json = await response.json();
    const values = json?.values?.GGXWDG_NP_GDP ?? {};
    for (const [iso, series] of Object.entries(values)) {
      if (!series || typeof series !== 'object') continue;
      const years = Object.keys(series).sort();
      for (let i = years.length - 1; i >= 0; i--) {
        const year = Number(years[i]);
        const value = Number(series[years[i]]);
        if (Number.isFinite(value) && year >= 2012) {
          result.set(iso, { value, year });
          break;
        }
      }
    }
  } catch (error) {
    console.warn(`Не удалось загрузить долг МВФ: ${error.message}`);
  }
  return result;
}

async function main() {
  const data = {};
  process.stdout.write('Загружаю долг МВФ (GGXWDG_NP_GDP)... ');
  data.imfDebt = await fetchImfDebt();
  console.log(`${data.imfDebt.size} стран`);
  for (const [key, code] of Object.entries(INDICATORS)) {
    process.stdout.write(`Загружаю ${key} (${code})... `);
    data[key] = await fetchIndicator(code);
    console.log(`${data[key].size} стран`);
  }

  const profiles = {};
  let fromWb = 0;
  for (const country of countries) {
    const id = country.id;
    const wbId = WB_ALIASES[id] || id;
    const seed = hash(id);
    const gdpBn = Math.max(0.1, country.gdp / 1000);
    const populationM = Math.max(0.01, (country.population || 0) / 1e6);
    const gdpPerCapita = (gdpBn * 1000) / populationM;
    const logIncome = Math.log10(Math.max(100, gdpPerCapita));

    const pick = (key) => data[key]?.get(wbId)?.value;
    const wbCorruption = pick('corruptionControl');
    const wbEffectiveness = pick('govEffectiveness');
    const wbStability = pick('politicalStability');
    const wbMilitary = pick('militaryGdp');
    const wbTax = pick('taxRevenue');
    const wbSocial = pick('socialContrib');
    const wbHealth = pick('health');
    const wbEducation = pick('education');
    const wbResearch = pick('research');
    const wbDebt = data.imfDebt?.get(wbId)?.value ?? pick('debt');
    const wbUnemployment = pick('unemployment');
    const wbArmedForces = pick('armedForces');
    const wbPopulation =
      id === 'TWN' ? country.population : null;

    const usedReal = [
      wbCorruption, wbEffectiveness, wbStability, wbMilitary, wbTax,
      wbSocial, wbHealth, wbResearch, wbDebt, wbUnemployment, wbArmedForces,
    ].filter((v) => v != null).length;
    if (usedReal >= 4) fromWb += 1;

    // --- Бюджет -----------------------------------------------------------
    let taxRate;
    if (wbTax != null) {
      // Всемирный банк отдаёт налоговые доходы без социальных взносов,
      // поэтому добавляем поправку на уровень доходов и взносы.
      taxRate = clamp(
        0.18 + wbTax / 100 + (logIncome - 3) * 0.03 + (seed - 0.5) * 0.05,
        0.16,
        0.44,
      );
    } else {
      taxRate = clamp(
        0.2 + (logIncome - 2.5) * 0.05 + (seed - 0.5) * 0.08,
        0.16,
        0.42,
      );
    }

    let militaryShare;
    if (wbMilitary != null) {
      militaryShare = clamp(wbMilitary / 100, 0.01, 0.10);
    } else {
      militaryShare = clamp(0.012 + seed * 0.03, 0.01, 0.06);
    }

    let socialShare;
    const socialParts = [wbHealth, wbEducation].filter((v) => v != null);
    if (socialParts.length > 0) {
      const sum = socialParts.reduce((a, b) => a + b, 0);
      socialShare = clamp((sum / 100) * 0.9 + 0.02, 0.05, 0.25);
    } else {
      socialShare = clamp(
        0.08 + (logIncome - 2.5) * 0.02 + (seed - 0.5) * 0.03,
        0.05,
        0.22,
      );
    }

    let researchShare;
    if (wbResearch != null) {
      researchShare = clamp(wbResearch / 100 + 0.002, 0.002, 0.03);
    } else {
      researchShare = clamp(
        0.004 + Math.max(0, logIncome - 2.5) * 0.004 + seed * 0.003,
        0.002,
        0.02,
      );
    }

    const intelShare = clamp(
      0.003 + (0.5 + (wbEffectiveness ?? 0)) * 0.001 + seed * 0.004,
      0.002,
      0.014,
    );
    const infraShare = clamp(
      0.022 + Math.max(0, 0.5 - (wbEffectiveness ?? 0)) * 0.008 + seed * 0.008,
      0.01,
      0.06,
    );

    let debtRatio;
    if (DEBT_OVERRIDES[id] != null) {
      debtRatio = DEBT_OVERRIDES[id];
    } else if (wbDebt != null) {
      debtRatio = clamp(wbDebt / 100, 0.05, 2.6);
    } else {
      debtRatio = clamp(
        0.25 + (logIncome - 2.3) * 0.12 + (seed - 0.5) * 0.35,
        0.08,
        0.9,
      );
    }
    const treasuryRatio = clamp(0.02 + seed * 0.04, 0.015, 0.07);

    // --- Политика и институты --------------------------------------------
    const baseStability = stabilityFallback(logIncome, wbStability);
    const stability = clamp(baseStability + (seed - 0.5) * 6, 25, 92);

    let corruption;
    if (wbCorruption != null) {
      corruption = clamp(35 - wbCorruption * 15, 3, 75);
    } else {
      corruption = clamp(
        75 - (logIncome - 2) * 22 + (seed - 0.5) * 20,
        4,
        78,
      );
    }

    const baseInfra = clamp(30 + (logIncome - 2) * 20, 10, 95);
    const infrastructure = clamp(
      baseInfra + (wbEffectiveness ?? 0) * 7 + (seed - 0.5) * 5,
      10,
      96,
    );

    let tech = clamp(1 + (logIncome - 2) * 2.5 + (seed - 0.5) * 0.5, 1, 9.5);
    if (wbResearch != null) {
      tech = clamp(tech + Math.min(2.2, wbResearch * 0.55), 1, 9.8);
    }
    tech = round(tech, 2);

    // --- Армия ------------------------------------------------------------
    let armyShare;
    if (wbArmedForces != null && country.population > 0) {
      const pop = country.population;
      armyShare = clamp(wbArmedForces / pop, 0.0008, 0.02);
    } else {
      armyShare = clamp(0.0012 + seed * 0.003, 0.0008, 0.008);
    }
    const manpowerShare = clamp(
      Math.max(0.0025, armyShare * 1.2 + 0.002),
      0.002,
      0.02,
    );

    const government = DEMOCRACIES.has(id)
      ? 'democracy'
      : AUTHORITARIAN.has(id)
      ? 'authoritarian'
      : 'hybrid';

    let researchFocus = 'balanced';
    if (militaryShare >= 0.035) researchFocus = 'military';
    else if (researchShare >= 0.022 || (wbResearch ?? 0) >= 2.4) {
      researchFocus = 'technology';
    } else if (infrastructure < 45 || infraShare >= 0.04) {
      researchFocus = 'infrastructure';
    } else if (taxRate >= 0.33 && stability >= 55) {
      researchFocus = 'economy';
    } else if (seed > 0.72) {
      researchFocus = 'intelligence';
    }

    const override = OVERRIDES[id] || {};
    profiles[id] = {
      taxRate: round(override.taxRate ?? taxRate),
      militaryShare: round(override.militaryShare ?? militaryShare),
      socialShare: round(socialShare),
      intelShare: round(intelShare),
      infraShare: round(infraShare),
      researchShare: round(researchShare),
      debtRatio: round(debtRatio, 3),
      treasuryRatio: round(treasuryRatio),
      stability: round(stability, 1),
      corruption: round(corruption, 1),
      infrastructure: round(infrastructure, 1),
      tech,
      armyShare: round(armyShare, 6),
      manpowerShare: round(manpowerShare),
      government: override.government ?? government,
      researchFocus,
      unemployment:
        wbUnemployment != null
          ? round(clamp(wbUnemployment, 2, 35), 1)
          : null,
    };
  }

  const output = {
    version: 1,
    generatedAt: new Date().toISOString(),
    source:
      'World Bank WDI/WGI (MS.MIL.XPND.GD.ZS, MS.MIL.TOTL.P1, GC.TAX.TOTL.GD.ZS, GC.TAX.SOCL.GD.ZS, SH.XPD.CHEX.GD.ZS, SE.XPD.TOTL.GD.ZS, GB.XPD.RSDV.GD.ZS, GC.DEBT.TOTL, CC.EST, GE.EST, PV.EST, SL.UEM.TOTL.ZS) + fallback',
    countries: profiles,
  };
  fs.writeFileSync(
    path.join(ROOT, 'assets/map/country_profiles.json'),
    JSON.stringify(output, null, 2),
    'utf8',
  );
  console.log(
    `Готово: ${Object.keys(profiles).length} стран, из них с реальными данными: ${fromWb}`,
  );
}

function stabilityFallback(logIncome, wbStability) {
  const base = clamp(50 + (logIncome - 2) * 12, 35, 85);
  if (wbStability == null) return base;
  return clamp(base + wbStability * 6, 25, 92);
}

main();

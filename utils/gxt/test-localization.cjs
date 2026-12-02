'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const languages = ['american', 'french', 'german', 'italian', 'spanish', 'russian', 'ukrainian'];
const required = [
    'FML_CNT', 'FML_TTL', 'FML_MOD', 'FML_LDD', 'FML_NXT', 'FML_NON',
    'FML_UPD', 'FML_ERR', 'FML_LCK', 'FML_RST', 'FML_APP', 'FML_HLP',
    'FEM_YES', 'FEM_NO', 'FEM_ON', 'FEM_OFF', 'FEDS_TB',
    'FEM_GBK', 'FEM_GAU', 'FEM_GVK', 'FEM_GGL', 'FEM_GDX',
    'FEM_SLA', 'FEA_HRT', 'FEA_HAU', 'AUT_MSG', 'SKIP'
];
const introKeys = [
    ...Array.from('MNOPQRS', suffix => 'INT2_' + suffix),
    'INT3_N',
    ...Array.from('ABCDEFGHIJKLMN', suffix => 'INT4_' + suffix)
];
const retranslated = {
    french: 'FET_GFX FED_AAS FED_WND FED_FLS FEM_CSB FEM_SCF FEM_ISL FEM_LOW FEM_MED FEM_HIG FEM_2PR FEC_FRC FEC_JOD FEC_JPR FEC_JDE FED_VPL FED_PRM FED_RGL FED_CLF FED_WLM FED_MBL FEM_NON FEC_TYP FET_AGS FEM_PED FEM_CAR',
    german: 'FEA_3DH FEM_VSC FEM_FRM FEA_MP3 FEM_2PR FED_WLM FEM_MOB FEM_NON FEM_PED FEM_CAR',
    italian: 'FEM_ON FEM_OFF FET_GFX FED_AAS FED_WND FED_FLS FEM_CSB FEM_SCF FEM_ISL FEM_LOW FEM_MED FEM_HIG FEM_2PR FEC_FRC FEC_JOD FEC_JPR FEC_JDE FED_VPL FED_PRM FED_RGL FED_CLF FED_WLM FED_MBL FEM_SIM FEM_NRM FEM_NON FEC_TYP FET_AGS FEM_PED FEM_CAR',
    spanish: 'FEM_PED FEM_CAR',
    ukrainian: 'FEM_2PR FEC_JPR FEC_JDE FEM_SIM FEM_NRM FEM_MOB FEM_NON'
};

function readTables(file) {
    const bytes = fs.readFileSync(file);
    const nameAt = at => bytes.toString('ascii', at, at + 8).split('\0', 1)[0];
    function chunk(at, tag) {
        assert.equal(bytes.toString('ascii', at, at + 4), tag, file + ': section at ' + at);
        const start = at + 8;
        const end = start + bytes.readUInt32LE(at + 4);
        assert(end <= bytes.length, file + ': truncated ' + tag);
        return {start, end};
    }

    const tableList = chunk(0, 'TABL');
    assert.equal((tableList.end - tableList.start) % 12, 0, file + ': invalid TABL');
    const tables = new Map();
    for (let at = tableList.start; at < tableList.end; at += 12) {
        const name = nameAt(at);
        const start = bytes.readUInt32LE(at + 8);
        assert(!tables.has(name), file + ': duplicate table ' + name);
        if (name !== 'MAIN') assert.equal(nameAt(start), name, file + ': invalid mission name');
        const keys = chunk(start + (name === 'MAIN' ? 0 : 8), 'TKEY');
        const data = chunk(keys.end, 'TDAT');
        assert.equal((keys.end - keys.start) % 12, 0, file + ': invalid TKEY size');
        assert.equal((data.end - data.start) % 2, 0, file + ': invalid TDAT size');
        const entries = new Map();
        for (let entry = keys.start; entry < keys.end; entry += 12) {
            const key = nameAt(entry + 4);
            if (entry !== keys.start)
                assert(nameAt(entry - 8) <= key, file + ': unsorted key ' + key);
            const offset = bytes.readUInt32LE(entry);
            assert.equal(offset % 2, 0, file + ': unaligned entry ' + key);
            const text = data.start + offset;
            let end = text;
            while (end + 1 < data.end && bytes.readUInt16LE(end)) end += 2;
            assert(end + 1 < data.end, file + ': unterminated entry ' + key);
            const values = entries.get(key) || [];
            values.push(bytes.toString('utf16le', text, end));
            entries.set(key, values);
        }
        tables.set(name, entries);
    }
    return tables;
}

const target = process.argv[2] || path.join(__dirname, '..', '..', 'res', 'TEXT');
const baseline = process.argv[3];
for (const language of languages) {
    const name = language + '.gxt';
    const tables = readTables(path.join(target, name));
    const main = tables.get('MAIN');
    const intro = tables.get('INTRO');
    assert(main && intro, name + ': no MAIN or INTRO');
    for (const key of required) {
        const value = main.get(key);
        assert(value && value.length === 1 && value[0].trim(), name + ': missing or duplicate ' + key);
        assert(!value[0].includes('\uFFFD'), name + ': invalid glyph in ' + key);
    }
    if (language === 'german') {
        assert.deepEqual(main.get('FEM_CAR'), ['VERKEHRSDICHTE'], name + ': traffic density must not absorb the HRTF label');
        assert.deepEqual(main.get('FEA_HRT'), ['HRTF'], name + ': invalid HRTF label');
    }
    // CText searches MAIN first; some original versions put INTRO labels there.
    for (const key of introKeys)
        assert((main.get(key) || intro.get(key))?.[0]?.trim(), name + ': missing intro subtitle ' + key);
    for (const [table, key] of [['ROCK1', 'RBM1_7'], ['LAWYER3', 'LAW3_A']])
        assert((main.get(key) || tables.get(table)?.get(key))?.[0]?.trim(), name + ': missing mission text ' + key);

    if (baseline) {
        const old = readTables(path.join(baseline, name));
        const intentional = new Set((retranslated[language] || '').split(' '));
        assert.deepEqual([...tables.keys()], [...old.keys()], name + ': mission table list changed');
        for (const [table, entries] of old)
            for (const [key, values] of entries) {
                const newValues = tables.get(table).get(key);
                if (table === 'MAIN' && intentional.has(key))
                    assert(newValues?.[0]?.trim(), name + ': retranslated key missing: ' + key);
                else
                    assert.deepEqual(newValues, values, name + ': existing text changed: ' + table + '/' + key);
            }
    }
    console.log(name + ': ' + required.length + ' UI labels and ' + introKeys.length + ' intro labels verified');
}

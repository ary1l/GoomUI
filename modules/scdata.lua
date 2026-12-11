--[[
* goomui: skillchain data for the hotbar hints (modules/hotbar.lua, modules/mobmarks.lua).
* From tHotBar state/skillchain.lua (Thorny, MIT): weaponskillResonationMap (WS id -> properties) and
* possibleSkillchains ({ result, open property, closing property }), checked in that order.
--]]

local M = {};

M.ws = {
    [1] = { 'Impaction' }, -- Combo
    [2] = { 'Reverberation', 'Impaction' }, -- Shoulder Tackle
    [3] = { 'Compression' }, -- One Inch Punch
    [4] = { 'Detonation' }, -- Backhand Blow
    [5] = { 'Impaction' }, -- Raging Fists
    [6] = { 'Liquefaction', 'Impaction' }, -- Spinning Attack
    [7] = { 'Transfixion', 'Impaction' }, -- Howling Fist
    [8] = { 'Fragmentation' }, -- Dragon Kick
    [9] = { 'Gravitation', 'Liquefaction' }, -- Asuran Fists
    [10] = { 'Light', 'Fusion' }, -- Final Heaven
    [11] = { 'Fusion', 'Transfixion' }, -- Ascetic's Fury
    [12] = { 'Gravitation', 'Liquefaction' }, -- Stringing Pummel
    [13] = { 'Induration', 'Detonation', 'Impaction' }, -- Tornado Kick
    [14] = { 'Light', 'Fragmentation' }, -- Victory Smite
    [15] = { 'Fusion', 'Reverberation' }, -- Shijin Spiral
    [16] = { 'Scission' }, -- Wasp Sting
    [17] = { 'Scission' }, -- Viper Bite
    [18] = { 'Reverberation' }, -- Shadowstitch
    [19] = { 'Detonation' }, -- Gust Slash
    [20] = { 'Detonation', 'Impaction' }, -- Cyclone
    [23] = { 'Scission', 'Detonation' }, -- Dancing Edge
    [24] = { 'Fragmentation' }, -- Shark Bite
    [25] = { 'Gravitation', 'Transfixion' }, -- Evisceration
    [26] = { 'Darkness', 'Gravitation' }, -- Mercy Stroke
    [27] = { 'Fusion', 'Compression' }, -- Mandalic Stab
    [28] = { 'Fragmentation', 'Distortion' }, -- Mordant Rime
    [29] = { 'Distortion', 'Scission' }, -- Pyrrhic Kleos
    [30] = { 'Scission', 'Detonation', 'Impaction' }, -- Aeolian Edge
    [31] = { 'Darkness', 'Distortion' }, -- Rudra's Storm
    [32] = { 'Scission' }, -- Fast Blade
    [33] = { 'Liquefaction' }, -- Burning Blade
    [34] = { 'Liquefaction', 'Detonation' }, -- Red Lotus Blade
    [35] = { 'Impaction' }, -- Flat Blade
    [36] = { 'Scission' }, -- Shining Blade
    [37] = { 'Scission' }, -- Seraph Blade
    [38] = { 'Reverberation', 'Impaction' }, -- Circle Blade
    [40] = { 'Scission', 'Impaction' }, -- Vorpal Blade
    [41] = { 'Gravitation' }, -- Swift Blade
    [42] = { 'Fragmentation', 'Scission' }, -- Savage Blade
    [43] = { 'Light', 'Fusion' }, -- Knights of Round
    [44] = { 'Fragmentation', 'Distortion' }, -- Death Blossom
    [45] = { 'Fusion', 'Reverberation' }, -- Atonement
    [46] = { 'Distortion', 'Scission' }, -- Expiacion
    [48] = { 'Scission' }, -- Hard Slash
    [49] = { 'Transfixion' }, -- Power Slash
    [50] = { 'Induration' }, -- Frostbite
    [51] = { 'Induration', 'Detonation' }, -- Freezebite
    [52] = { 'Reverberation' }, -- Shockwave
    [53] = { 'Scission' }, -- Crescent Moon
    [54] = { 'Scission', 'Impaction' }, -- Sickle Moon
    [55] = { 'Fragmentation' }, -- Spinning Slash
    [56] = { 'Fragmentation', 'Distortion' }, -- Ground Strike
    [57] = { 'Light', 'Fusion' }, -- Scourge
    [58] = { 'Induration', 'Detonation', 'Impaction' }, -- Herculean Slash
    [59] = { 'Light', 'Distortion' }, -- Torcleaver
    [60] = { 'Fragmentation', 'Scission' }, -- Resolution
    [61] = { 'Light', 'Fragmentation' }, -- Dimidiation
    [62] = { 'Detonation', 'Compression', 'Distortion' }, -- Fimbulvetr
    [64] = { 'Detonation', 'Impaction' }, -- Raging Axe
    [65] = { 'Induration', 'Reverberation' }, -- Smash Axe
    [66] = { 'Detonation' }, -- Gale Axe
    [67] = { 'Scission', 'Impaction' }, -- Avalanche Axe
    [68] = { 'Liquefaction', 'Scission', 'Impaction' }, -- Spinning Axe
    [69] = { 'Scission' }, -- Rampage
    [70] = { 'Scission', 'Impaction' }, -- Calamity
    [71] = { 'Fusion' }, -- Mistral Axe
    [72] = { 'Fusion', 'Reverberation' }, -- Decimation
    [73] = { 'Darkness', 'Gravitation' }, -- Onslaught
    [74] = { 'Gravitation', 'Reverberation' }, -- Primal Rend
    [75] = { 'Scission', 'Detonation' }, -- Bora Axe
    [76] = { 'Darkness', 'Fragmentation' }, -- Cloudsplitter
    [77] = { 'Distortion', 'Detonation' }, -- Ruinator
    [78] = { 'Liquefaction', 'Impaction', 'Fragmentation' }, -- Blitz
    [80] = { 'Impaction' }, -- Shield Break
    [81] = { 'Scission' }, -- Iron Tempest
    [82] = { 'Reverberation', 'Scission' }, -- Sturmwind
    [83] = { 'Impaction' }, -- Armor Break
    [84] = { 'Compression' }, -- Keen Edge
    [85] = { 'Impaction' }, -- Weapon Break
    [86] = { 'Induration', 'Reverberation' }, -- Raging Rush
    [87] = { 'Distortion' }, -- Full Break
    [88] = { 'Distortion', 'Detonation' }, -- Steel Cyclone
    [89] = { 'Light', 'Fusion' }, -- Metatron Torment
    [90] = { 'Fragmentation', 'Scission' }, -- King's Justice
    [91] = { 'Scission', 'Detonation', 'Impaction' }, -- Fell Cleave
    [92] = { 'Light', 'Fragmentation' }, -- Ukko's Fury
    [93] = { 'Fusion', 'Compression' }, -- Upheaval
    [94] = { 'Transfixion', 'Scission', 'Gravitation' }, -- Disaster
    [96] = { 'Scission' }, -- Slice
    [97] = { 'Reverberation' }, -- Dark Harvest
    [98] = { 'Induration', 'Reverberation' }, -- Shadow of Death
    [99] = { 'Compression', 'Scission' }, -- Nightmare Scythe
    [100] = { 'Reverberation', 'Scission' }, -- Spinning Scythe
    [101] = { 'Transfixion', 'Scission' }, -- Vorpal Scythe
    [102] = { 'Induration' }, -- Guillotine
    [103] = { 'Distortion' }, -- Cross Reaper
    [104] = { 'Distortion', 'Scission' }, -- Spiral Hell
    [105] = { 'Darkness', 'Gravitation' }, -- Catastrophe
    [106] = { 'Fusion', 'Compression' }, -- Insurgency
    [107] = { 'Compression', 'Reverberation' }, -- Infernal Scythe
    [108] = { 'Darkness', 'Distortion' }, -- Quietus
    [109] = { 'Gravitation', 'Reverberation' }, -- Entropy
    [110] = { 'Induration', 'Reverberation', 'Fusion' }, -- Origin
    [112] = { 'Transfixion' }, -- Double Thrust
    [113] = { 'Transfixion', 'Impaction' }, -- Thunder Thrust
    [114] = { 'Transfixion', 'Impaction' }, -- Raiden Thrust
    [115] = { 'Impaction' }, -- Leg Sweep
    [116] = { 'Compression' }, -- Penta Thrust
    [117] = { 'Reverberation', 'Transfixion' }, -- Vorpal Thrust
    [118] = { 'Transfixion', 'Impaction' }, -- Skewer
    [119] = { 'Fusion' }, -- Wheeling Thrust
    [120] = { 'Gravitation', 'Induration' }, -- Impulse Drive
    [121] = { 'Light', 'Distortion' }, -- Geirskogul
    [122] = { 'Fusion', 'Transfixion' }, -- Drakesbane
    [123] = { 'Transfixion', 'Scission' }, -- Sonic Thrust
    [124] = { 'Light', 'Fragmentation' }, -- Camlann's Torment
    [125] = { 'Gravitation', 'Transfixion' }, -- Stardiver
    [126] = { 'Transfixion', 'Scission', 'Gravitation' }, -- Diarmuid
    [128] = { 'Transfixion' }, -- Blade: Rin
    [129] = { 'Scission' }, -- Blade: Retsu
    [130] = { 'Reverberation' }, -- Blade: Teki
    [131] = { 'Induration', 'Detonation' }, -- Blade: To
    [132] = { 'Transfixion', 'Impaction' }, -- Blade: Chi
    [133] = { 'Compression' }, -- Blade: Ei
    [134] = { 'Detonation', 'Impaction' }, -- Blade: Jin
    [135] = { 'Gravitation' }, -- Blade: Ten
    [136] = { 'Gravitation', 'Transfixion' }, -- Blade: Ku
    [137] = { 'Darkness', 'Fragmentation' }, -- Blade: Metsu
    [138] = { 'Fragmentation', 'Compression' }, -- Blade: Kamu
    [139] = { 'Reverberation', 'Scission' }, -- Blade: Yu
    [140] = { 'Darkness', 'Gravitation' }, -- Blade: Hi
    [141] = { 'Fusion', 'Impaction' }, -- Blade: Shun
    [142] = { 'Induration', 'Reverberation', 'Fusion' }, -- Zesho Meppo
    [144] = { 'Transfixion', 'Scission' }, -- Tachi: Enpi
    [145] = { 'Induration' }, -- Tachi: Hobaku
    [146] = { 'Transfixion', 'Impaction' }, -- Tachi: Goten
    [147] = { 'Liquefaction' }, -- Tachi: Kagero
    [148] = { 'Scission', 'Detonation' }, -- Tachi: Jinpu
    [149] = { 'Reverberation', 'Impaction' }, -- Tachi: Koki
    [150] = { 'Induration', 'Detonation' }, -- Tachi: Yukikaze
    [151] = { 'Distortion', 'Reverberation' }, -- Tachi: Gekko
    [152] = { 'Fusion', 'Compression' }, -- Tachi: Kasha
    [153] = { 'Light', 'Fragmentation' }, -- Tachi: Kaiten
    [154] = { 'Gravitation', 'Induration' }, -- Tachi: Rana
    [155] = { 'Compression', 'Scission' }, -- Tachi: Ageha
    [156] = { 'Light', 'Distortion' }, -- Tachi: Fudo
    [157] = { 'Fragmentation', 'Compression' }, -- Tachi: Shoha
    [158] = { 'Fusion' }, -- Tachi: Suikawari
    [159] = { 'Detonation', 'Compression', 'Distortion' }, -- Tachi: Mumei
    [160] = { 'Impaction' }, -- Shining Strike
    [161] = { 'Impaction' }, -- Seraph Strike
    [162] = { 'Reverberation' }, -- Brainshaker
    [165] = { 'Induration', 'Reverberation' }, -- Skullbreaker
    [166] = { 'Detonation', 'Impaction' }, -- True Strike
    [167] = { 'Impaction' }, -- Judgment
    [168] = { 'Fusion' }, -- Hexa Strike
    [169] = { 'Fragmentation', 'Compression' }, -- Black Halo
    [170] = { 'Light', 'Fragmentation' }, -- Randgrith
    [172] = { 'Induration', 'Reverberation' }, -- Flash Nova
    [174] = { 'Fusion', 'Impaction' }, -- Realmrazer
    [175] = { 'Darkness', 'Fragmentation' }, -- Exudation
    [176] = { 'Impaction' }, -- Heavy Swing
    [177] = { 'Impaction' }, -- Rock Crusher
    [178] = { 'Detonation', 'Impaction' }, -- Earth Crusher
    [179] = { 'Compression', 'Reverberation' }, -- Starburst
    [180] = { 'Compression', 'Reverberation' }, -- Sunburst
    [181] = { 'Detonation' }, -- Shell Crusher
    [182] = { 'Liquefaction', 'Impaction' }, -- Full Swing
    [184] = { 'Gravitation', 'Reverberation' }, -- Retribution
    [185] = { 'Darkness', 'Distortion' }, -- Gate of Tartarus
    [186] = { 'Fragmentation', 'Distortion' }, -- Vidohunir
    [187] = { 'Fusion', 'Reverberation' }, -- Garland of Bliss
    [188] = { 'Gravitation', 'Transfixion' }, -- Omniscience
    [189] = { 'Compression', 'Reverberation' }, -- Cataclysm
    [191] = { 'Gravitation', 'Induration' }, -- Shattersoul
    [192] = { 'Liquefaction', 'Transfixion' }, -- Flaming Arrow
    [193] = { 'Reverberation', 'Transfixion' }, -- Piercing Arrow
    [194] = { 'Liquefaction', 'Transfixion' }, -- Dulling Arrow
    [196] = { 'Reverberation', 'Transfixion', 'Detonation' }, -- Sidewinder
    [197] = { 'Induration', 'Transfixion' }, -- Blast Arrow
    [198] = { 'Fusion' }, -- Arching Arrow
    [199] = { 'Fusion', 'Transfixion' }, -- Empyreal Arrow
    [200] = { 'Light', 'Distortion' }, -- Namas Arrow
    [201] = { 'Reverberation', 'Transfixion' }, -- Refulgent Arrow
    [202] = { 'Light', 'Fusion' }, -- Jishnu's Radiance
    [203] = { 'Fragmentation', 'Transfixion' }, -- Apex Arrow
    [204] = { 'Transfixion', 'Scission', 'Gravitation' }, -- Sarv
    [208] = { 'Liquefaction', 'Transfixion' }, -- Hot Shot
    [209] = { 'Reverberation', 'Transfixion' }, -- Split Shot
    [210] = { 'Liquefaction', 'Transfixion' }, -- Sniper Shot
    [212] = { 'Reverberation', 'Transfixion', 'Detonation' }, -- Slug Shot
    [213] = { 'Induration', 'Transfixion' }, -- Blast Shot
    [214] = { 'Fusion' }, -- Heavy Shot
    [215] = { 'Fusion', 'Transfixion' }, -- Detonator
    [216] = { 'Darkness', 'Fragmentation' }, -- Coronach
    [217] = { 'Fragmentation', 'Scission' }, -- Trueflight
    [218] = { 'Gravitation', 'Transfixion' }, -- Leaden Salute
    [219] = { 'Induration', 'Detonation', 'Impaction' }, -- Numbing Shot
    [220] = { 'Darkness', 'Gravitation' }, -- Wildfire
    [221] = { 'Fusion', 'Reverberation' }, -- Last Stand
    [222] = { 'Induration', 'Reverberation', 'Fusion' }, -- Terminus
    [224] = { 'Fragmentation', 'Scission' }, -- Exenterator
    [225] = { 'Light', 'Distortion' }, -- Chant du Cygne
    [226] = { 'Gravitation', 'Scission' }, -- Requiescat
    [227] = { 'Light' }, -- Knights of Rotund
    [228] = { 'Light' }, -- Final Paradise
    [229] = { 'Fusion' }, -- Fast Blade II
    [230] = { 'Distortion' }, -- Dragon Blow
    [231] = { 'Detonation', 'Compression', 'Distortion' }, -- Maru Kala
    [232] = { 'Liquefaction', 'Impaction', 'Fragmentation' }, -- Ruthless Stroke
    [233] = { 'Detonation', 'Compression', 'Distortion' }, -- Imperator
    [234] = { 'Transfixion', 'Scission', 'Gravitation' }, -- Dagda
    [235] = { 'Induration', 'Reverberation', 'Fusion' }, -- Oshala
    [238] = { 'Light', 'Fragmentation' }, -- Uriel Blade
};

M.chains = {
    { 'Light', 'Light', 'Light' },
    { 'Light', 'Fragmentation', 'Fusion' },
    { 'Light', 'Fusion', 'Fragmentation' },
    { 'Darkness', 'Darkness', 'Darkness' },
    { 'Darkness', 'Distortion', 'Gravitation' },
    { 'Darkness', 'Gravitation', 'Distortion' },
    { 'Fusion', 'Liquefaction', 'Impaction' },
    { 'Fusion', 'Distortion', 'Fusion' },
    { 'Gravitation', 'Detonation', 'Compression' },
    { 'Gravitation', 'Fusion', 'Gravitation' },
    { 'Distortion', 'Transfixion', 'Scission' },
    { 'Distortion', 'Fragmentation', 'Distortion' },
    { 'Fragmentation', 'Induration', 'Reverberation' },
    { 'Fragmentation', 'Gravitation', 'Fragmentation' },
    { 'Liquefaction', 'Impaction', 'Liquefaction' },
    { 'Liquefaction', 'Scission', 'Liquefaction' },
    { 'Scission', 'Liquefaction', 'Scission' },
    { 'Scission', 'Detonation', 'Scission' },
    { 'Reverberation', 'Scission', 'Reverberation' },
    { 'Reverberation', 'Transfixion', 'Reverberation' },
    { 'Detonation', 'Scission', 'Detonation' },
    { 'Detonation', 'Impaction', 'Detonation' },
    { 'Detonation', 'Compression', 'Detonation' },
    { 'Induration', 'Reverberation', 'Induration' },
    { 'Impaction', 'Reverberation', 'Impaction' },
    { 'Impaction', 'Induration', 'Impaction' },
    { 'Transfixion', 'Compression', 'Transfixion' },
    { 'Compression', 'Transfixion', 'Compression' },
    { 'Compression', 'Induration', 'Compression' },
};

-- level: 1 one element, 2 two, 3 Light / Darkness, 4 a second Light / Darkness (Light2 / Darkness2)
M.level = { Fusion = 2, Fragmentation = 2, Gravitation = 2, Distortion = 2, Light = 3, Darkness = 3, Light2 = 4, Darkness2 = 4,
    Radiance = 4, Umbra = 4 };

-- Spells that open / close a skillchain (spell id = the resource's Index), from tHotBar state/skillchain.lua:
-- immanenceResonationMap (with Immanence, buff 470) and chainAffinityResonationMap (with Chain Affinity 164 or Azure
-- Lore 163; buff ids: Windower buffs). A spell under one opens a chain at depth 1, as tHotBar.
M.immanence = {
    [144] = { 'Liquefaction' }, -- Fire
    [145] = { 'Liquefaction' }, -- Fire II
    [146] = { 'Liquefaction' }, -- Fire III
    [147] = { 'Liquefaction' }, -- Fire IV
    [148] = { 'Liquefaction' }, -- Fire V
    [149] = { 'Induration' }, -- Blizzard
    [150] = { 'Induration' }, -- Blizzard II
    [151] = { 'Induration' }, -- Blizzard III
    [152] = { 'Induration' }, -- Blizzard IV
    [153] = { 'Induration' }, -- Blizzard V
    [154] = { 'Detonation' }, -- Aero
    [155] = { 'Detonation' }, -- Aero II
    [156] = { 'Detonation' }, -- Aero III
    [157] = { 'Detonation' }, -- Aero IV
    [158] = { 'Detonation' }, -- Aero V
    [159] = { 'Scission' }, -- Stone
    [160] = { 'Scission' }, -- Stone II
    [161] = { 'Scission' }, -- Stone III
    [162] = { 'Scission' }, -- Stone IV
    [163] = { 'Scission' }, -- Stone V
    [164] = { 'Impaction' }, -- Thunder
    [165] = { 'Impaction' }, -- Thunder II
    [166] = { 'Impaction' }, -- Thunder III
    [167] = { 'Impaction' }, -- Thunder IV
    [168] = { 'Impaction' }, -- Thunder V
    [169] = { 'Reverberation' }, -- Water
    [170] = { 'Reverberation' }, -- Water II
    [171] = { 'Reverberation' }, -- Water III
    [172] = { 'Reverberation' }, -- Water IV
    [173] = { 'Reverberation' }, -- Water V
    [278] = { 'Scission' }, -- Geohelix
    [279] = { 'Reverberation' }, -- Hydrohelix
    [280] = { 'Detonation' }, -- Anemohelix
    [281] = { 'Liquefaction' }, -- Pyrohelix
    [282] = { 'Induration' }, -- Cryohelix
    [283] = { 'Impaction' }, -- Ionohelix
    [284] = { 'Compression' }, -- Noctohelix
    [285] = { 'Transfixion' }, -- Luminohelix
    [503] = { 'Compression' }, -- Impact
};
M.affinity = {
    [519] = { 'Transfixion', 'Scission' }, -- Screwdriver
    [527] = { 'Detonation' }, -- Smite of Rage
    [529] = { 'Liquefaction' }, -- Bludgeon
    [539] = { 'Compression', 'Reverberation' }, -- Terror Touch
    [540] = { 'Scission', 'Detonation' }, -- Spinal Cleave
    [543] = { 'Induration' }, -- Mandibular Bite
    [545] = { 'Compression' }, -- Sickle Slash
    [551] = { 'Reverberation' }, -- Power Attack
    [554] = { 'Compression', 'Reverberation' }, -- Death Scissors
    [560] = { 'Induration' }, -- Frenetic Rip
    [564] = { 'Impaction' }, -- Body Slam
    [567] = { 'Transfixion' }, -- Helldive
    [569] = { 'Impaction' }, -- Jet Stream
    [577] = { 'Detonation' }, -- Foot Kick
    [585] = { 'Fragmentation' }, -- Ram Charge
    [587] = { 'Scission' }, -- Claw Cyclone
    [589] = { 'Transfixion', 'Impaction' }, -- Dimensional Death
    [594] = { 'Liquefaction', 'Impaction' }, -- Uppercut
    [596] = { 'Liquefaction' }, -- Pinecone Bomb
    [597] = { 'Reverberation' }, -- Sprout Smack
    [599] = { 'Compression' }, -- Queasyshroom
    [603] = { 'Transfixion' }, -- Wild Oats
    [611] = { 'Distortion' }, -- Disseverment
    [617] = { 'Gravitation' }, -- Vertical Cleave
    [620] = { 'Impaction' }, -- Battle Dance
    [622] = { 'Induration' }, -- Grand Slam
    [623] = { 'Impaction' }, -- Head Butt
    [628] = { 'Impaction' }, -- Frypan
    [631] = { 'Reverberation' }, -- Hydro Shot
    [638] = { 'Transfixion' }, -- Feather Storm
    [640] = { 'Reverberation' }, -- Tail Slap
    [641] = { 'Detonation' }, -- Hysteric Barrage
    [643] = { 'Fusion' }, -- Cannonball
    [650] = { 'Induration', 'Detonation' }, -- Seedspray
    [652] = { 'Transfixion' }, -- Spiral Spin
    [653] = { 'Liquefaction', 'Impaction' }, -- Asuran Claws
    [654] = { 'Fragmentation' }, -- Sub-zero Smash
    [665] = { 'Fusion' }, -- Final Sting
    [666] = { 'Fusion', 'Impaction' }, -- Goblin Rush
    [667] = { 'Transfixion', 'Scission' }, -- Vanity Dive
    [669] = { 'Scission', 'Detonation' }, -- Whirl of Rage
    [670] = { 'Gravitation', 'Transfixion' }, -- Benthic Typhoon
    [673] = { 'Distortion', 'Scission' }, -- Quad. Continuum
    [677] = { 'Compression', 'Scission' }, -- Empty Thrash
    [682] = { 'Liquefaction', 'Detonation' }, -- Delta Thrust
    [688] = { 'Fragmentation', 'Transfixion' }, -- Heavy Strike
    [692] = { 'Detonation' }, -- Sudden Lunge
    [693] = { 'Liquefaction', 'Scission', 'Impaction' }, -- Quadrastrike
    [697] = { 'Gravitation' }, -- Amorphic Spikes
    [699] = { 'Distortion', 'Scission' }, -- Barbed Crescent
    [704] = { 'Gravitation' }, -- Paralyzing Triad
    [706] = { 'Fragmentation' }, -- Glutinous Dart
    [709] = { 'Fusion' }, -- Thrashing Assault
    [714] = { 'Gravitation', 'Reverberation' }, -- Sinker Drill
    [723] = { 'Fragmentation', 'Distortion' }, -- Saurian Slide
    [740] = { 'Light', 'Fragmentation' }, -- Tourbillion
    [742] = { 'Darkness', 'Gravitation' }, -- Bilgestorm
    [743] = { 'Darkness', 'Distortion' }, -- Bloodrake
    [885] = { 'Scission' }, -- Geohelix II
    [886] = { 'Reverberation' }, -- Hydrohelix II
    [887] = { 'Detonation' }, -- Anemohelix II
    [888] = { 'Liquefaction' }, -- Pyrohelix II
    [889] = { 'Induration' }, -- Cryohelix II
    [890] = { 'Impaction' }, -- Ionohelix II
    [891] = { 'Compression' }, -- Noctohelix II
    [892] = { 'Transfixion' }, -- Luminohelix II
};

return M;

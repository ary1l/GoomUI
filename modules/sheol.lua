--[[
* goomui: Odyssey resistances on the target bar (goomui page Odyssey, Sortie, Pool > Odyssey resistances).
*
* sheolhelper's resistance table (Marian Arlt / Deridjian; Ashita v4 port 2.1a): for a Nostos / Agon mob, its weapon
* and element damage taken and whether Cruel Joke can land, as a row in the target panel's colours.
*
* Shown for "Nostos <family>" / "Agon <family>" in any zone, and for a bare family name in Walk of Echoes [P1] / [P2]
* (zones 298 / 279: Odyssey; ids as Ashita's libs/ffxi/dats/npcs.lua). sheolhelper's rules otherwise:
*   - family: the name without "Nostos " / "Agon "; names containing 'Halo' are skipped;
*   - a family needs its resistance line and its type, or nothing is shown;
*   - the type's Odyssey bonus takes 0.5 off that weapon type ('Magic': off every element; 'Unknown': none);
*   - shown as % rounded (no % sign); weapon above 100 green, below red; best element(s) green, below 100 red;
*     Cruel Joke red when its value is 0 (cannot land), else green.
* Shown differently from sheolhelper: an exact 100 is dimmed (so weak and resist stand out), and the best element is
* green only above 100 (all 100: none green); another element above 100 is white.
* 'Cleric' is in both Quadav and Mamool: Mamool here, the family resistances.lua's line is for (types.lua's note;
* sheolhelper itself picks whichever pairs() meets first).
*
* sheolhelper's notes on the data, kept: resistances.lua "is NOT meant to be an accurate representation of actual real
* game data": a compilation of user observations, normalized to steps of 0.125, beastmen kings given their family's
* line. The type bonus is "strictly made up from observations made by the user base and has not been confirmed by
* SquareEnix" (types.lua).
*
* The two tables below are sheolhelper's resistances.lua and types.lua, reformatted (types in their file order).
*
* BSD 3-Clause License
*
* Copyright (c) 2022, Marian Arlt
* All rights reserved.
*
* Redistribution and use in source and binary forms, with or without
* modification, are permitted provided that the following conditions are met:
*
* 1. Redistributions of source code must retain the above copyright notice, this
*    list of conditions and the following disclaimer.
*
* 2. Redistributions in binary form must reproduce the above copyright notice,
*    this list of conditions and the following disclaimer in the documentation
*    and/or other materials provided with the distribution.
*
* 3. Neither the name of this software nor the name of the copyright holder nor the
*    names of its contributors may be used to endorse or promote products derived
*    from this software without specific prior written permission.
*
* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
* AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
* IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
* DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
* FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
* DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
* SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
* CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
* OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
* OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
--]]

local M = {};

local ODYSSEY = { [298] = true, [279] = true }; -- Walk of Echoes [P1], [P2]

-- family -> { Slashing, Piercing, Blunt, Cruel Joke, Fire, Ice, Wind, Earth, Thunder, Water, Light, Dark }
local RES = {
    ['Adjudicator']      = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.125, 0.500, 1.125, 0.625 },
    ['Aegypius']         = { 1.000, 1.250, 1.000, 0.000, 1.250, 1.500, 1.000, 1.000, 1.250, 1.250, 1.250, 1.250 },
    ['Ahriman']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.250, 0.375 },
    ['Ailuros']          = { 1.000, 1.000, 1.000, 0.000, 1.250, 1.250, 1.250, 1.500, 1.000, 1.250, 1.250, 1.250 },
    ['Akidu']            = { 1.000, 1.250, 1.000, 0.000, 1.000, 1.250, 0.875, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Allergorhai']      = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.125, 0.875, 1.000, 1.000, 1.250, 0.875 },
    ['Ameretat']         = { 1.000, 1.000, 1.000, 0.000, 1.500, 1.250, 1.250, 1.250, 1.250, 0.500, 1.250, 0.500 },
    ['Apkallu']          = { 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.125, 0.875, 0.500, 1.000, 1.000 },
    ['Archer']           = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.250, 1.250, 1.250, 1.500, 1.250, 1.250 },
    ['Archon']           = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Asena']            = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Azdaha']           = { 1.000, 1.000, 1.000, 0.000, 0.500, 1.000, 0.875, 1.000, 1.000, 1.000, 0.375, 1.250 },
    ['Bat']              = { 1.000, 1.250, 1.000, 0.000, 1.000, 1.125, 1.250, 1.000, 1.250, 1.000, 1.250, 0.500 },
    ['Bats']             = { 1.000, 1.250, 1.000, 0.000, 1.000, 1.125, 1.250, 1.000, 1.250, 1.000, 1.250, 0.500 },
    ['Bendigeidfran']    = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.125, 1.000, 1.000, 1.000 },
    ['Bes']              = { 1.000, 1.000, 0.750, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 0.875 },
    ['Beetle']           = { 1.000, 1.000, 1.000, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.250, 1.000 },
    ['Bhoot']            = { 0.750, 0.750, 0.500, 0.000, 1.250, 0.375, 1.125, 1.000, 1.125, 1.125, 1.250, 0.375 },
    ['Bigbird']          = { 0.750, 1.250, 0.750, 0.000, 0.875, 1.500, 0.500, 0.875, 0.875, 0.875, 0.875, 0.875 },
    ['Black Belt']       = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.250, 1.250, 1.250, 1.500, 1.250, 1.250 },
    ['Black Pudding']    = { 0.750, 0.750, 0.625, 0.000, 1.125, 0.875, 0.875, 0.875, 1.125, 0.625, 1.125, 0.750 },
    ['Bomb']             = { 1.000, 1.000, 1.000, 0.000, 1.250, 0.500, 0.500, 0.500, 0.500, 0.500, 0.500, 0.500 },
    ['Brachys']          = { 1.000, 1.000, 1.000, 0.000, 1.250, 1.500, 1.250, 1.250, 1.500, 0.750, 1.250, 1.250 },
    ['Bruiser']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Buffalo']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.125, 1.000, 1.000 },
    ['Bugard']           = { 1.000, 1.000, 1.000, 1.000, 0.750, 1.250, 1.125, 1.125, 1.125, 1.125, 0.750, 1.125 },
    ['Bygul']            = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.125, 1.000, 1.000, 1.000, 1.000 },
    ['Champion']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Chaos Steward']    = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 0.875 },
    ['Chelamma']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 0.875, 1.250, 0.875 },
    ['Chigoe']           = { 1.000, 1.000, 1.000, 0.000, 1.125, 1.125, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Chirurgeon']       = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Chnubis']          = { 1.000, 1.000, 1.000, 0.000, 0.500, 1.250, 0.500, 1.250, 1.250, 1.500, 1.000, 1.000 },
    ['Clearmind']        = { 1.000, 1.000, 1.000, 0.000, 0.625, 1.000, 1.125, 1.000, 1.000, 1.250, 1.125, 1.125 },
    ['Cleric']           = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 0.875, 1.000, 1.000, 1.000, 0.875, 1.000 },
    ['Clot']             = { 0.500, 0.500, 0.250, 0.000, 1.125, 1.125, 1.250, 1.125, 1.125, 1.125, 0.875, 0.875 },
    ['Cluster']          = { 1.000, 1.000, 1.000, 0.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Cockatrice']       = { 1.000, 1.000, 1.000, 1.000, 1.000, 1.250, 1.250, 0.875, 1.000, 1.000, 1.000, 1.000 },
    ['Coeurl']           = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.250, 1.250, 1.500, 1.000, 1.250, 1.250, 1.250 },
    ['Colibri']          = { 1.000, 1.250, 1.000, 1.000, 0.875, 1.000, 0.500, 0.875, 0.875, 0.875, 1.000, 0.875 },
    ['Corse']            = { 0.500, 0.875, 1.250, 0.000, 1.125, 0.625, 1.000, 0.625, 1.000, 1.000, 1.250, 0.500 },
    ['Count Malefis']    = { 1.000, 1.000, 1.000, 0.000, 0.875, 0.500, 0.625, 0.625, 0.875, 0.875, 1.125, 0.125 },
    ['Crab']             = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.500, 1.250, 1.250, 1.500, 0.750, 1.250, 1.250 },
    ['Crawler']          = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.500, 1.250, 1.000, 1.500, 1.250, 1.000, 1.500 },
    ['Crusader']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.250, 1.250, 1.250, 1.500, 1.250, 1.250 },
    ['Cynara']           = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 0.500, 0.875, 1.250 },
    ['Dabbat al-Ard']    = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Dahak']            = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Damselfly']        = { 1.000, 1.250, 1.000, 1.000, 1.000, 1.250, 0.875, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Damysus']          = { 1.000, 1.000, 1.000, 0.000, 1.250, 1.000, 1.000, 1.000, 1.125, 1.000, 1.000, 1.250 },
    ['Defender']         = { 1.000, 1.000, 1.000, 0.000, 0.625, 1.000, 1.125, 1.000, 1.000, 1.250, 1.125, 1.125 },
    ['Defoliator']       = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.500, 1.250, 1.000, 1.500, 1.250, 1.000, 1.500 },
    ['Dhalmel']          = { 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.250, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Dignitary']        = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.125, 0.500, 1.125, 0.625 },
    ['Dione']            = { 1.000, 1.000, 1.000, 0.000, 1.250, 1.125, 1.000, 1.000, 1.000, 1.000, 0.875, 1.000 },
    ['Diremite']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.250, 1.250, 1.000 },
    ['Doom Toad']        = { 1.000, 1.000, 1.000, 0.000, 1.250, 0.625, 1.000, 1.000, 1.000, 0.625, 1.250, 0.125 },
    ['Drake']            = { 1.000, 1.000, 1.000, 0.000, 0.500, 1.000, 0.875, 1.000, 1.000, 1.000, 0.375, 1.250 },
    ['Draugar']          = { 0.875, 0.500, 1.250, 0.000, 1.250, 0.750, 1.125, 1.125, 1.125, 1.125, 1.250, 0.500 },
    ['Eft']              = { 1.000, 1.000, 1.000, 1.000, 1.125, 1.250, 0.750, 0.750, 1.125, 1.250, 1.125, 1.125 },
    ['Enchanter']        = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Eurytus']          = { 1.000, 1.000, 1.000, 0.000, 1.250, 1.000, 1.000, 1.000, 1.125, 1.000, 1.000, 1.250 },
    ['Eruca']            = { 1.000, 1.000, 1.000, 1.000, 0.875, 1.500, 1.125, 1.000, 1.500, 1.250, 1.000, 1.500 },
    ['Evil Weapon']      = { 1.000, 1.000, 1.000, 0.000, 1.250, 0.875, 0.875, 0.875, 0.875, 0.875, 1.250, 0.875 },
    ['Evoker']           = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Fighter']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.250, 1.250, 1.250, 1.500, 1.250, 1.250 },
    ['Fish']             = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.500, 1.250, 1.250, 1.500, 0.375, 1.250, 1.250 },
    ['Flan']             = { 0.750, 0.750, 0.625, 0.000, 1.125, 0.875, 0.875, 0.875, 1.125, 0.625, 1.125, 0.750 },
    ['Fly']              = { 1.000, 1.250, 1.000, 1.000, 1.000, 1.250, 0.875, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Flytrap']          = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.125, 1.000, 1.000, 1.000, 1.000, 0.875, 1.000 },
    ['Footsoldier']      = { 1.000, 1.000, 1.000, 0.000, 0.625, 1.000, 1.125, 1.000, 1.000, 1.250, 1.125, 1.125 },
    ['Fornax']           = { 1.000, 1.000, 1.000, 0.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Funguar']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 0.500, 1.250, 0.500 },
    ['Gaganbo']          = { 1.000, 1.250, 1.000, 1.000, 1.000, 1.250, 0.875, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Gandji']           = { 0.750, 1.250, 0.750, 0.000, 0.875, 1.500, 0.500, 0.875, 0.875, 0.875, 0.875, 0.875 },
    ['Ghoul']            = { 0.875, 0.500, 1.250, 0.000, 1.500, 1.000, 1.250, 1.250, 1.250, 1.250, 1.500, 0.500 },
    ['Ghost']            = { 0.750, 0.750, 0.500, 0.000, 1.500, 0.500, 1.250, 1.000, 1.250, 1.250, 1.500, 0.500 },
    ['Giant']            = { 1.000, 1.000, 1.000, 0.000, 0.750, 0.750, 0.750, 0.750, 0.750, 0.750, 0.750, 0.750 },
    ['Gloios']           = { 0.500, 0.500, 0.250, 0.000, 1.500, 1.250, 1.250, 1.250, 1.250, 1.250, 1.250, 1.250 },
    ['Goobbue']          = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.125, 1.000, 1.000, 1.250 },
    ['Gravehaunter']     = { 1.000, 1.000, 1.000, 0.000, 1.250, 0.750, 1.125, 0.750, 1.125, 1.125, 1.500, 0.625 },
    ['Harpe']            = { 1.000, 1.000, 1.000, 0.000, 1.250, 0.875, 0.875, 0.875, 0.875, 0.875, 1.250, 0.875 },
    ['Hecteyes']         = { 1.000, 1.000, 0.750, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 0.875 },
    ['Heretic']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 0.875, 1.000, 1.000, 1.000, 0.875, 1.000 },
    ['Hound']            = { 1.125, 1.000, 1.000, 0.000, 1.500, 0.500, 1.250, 1.000, 1.250, 1.250, 1.500, 0.500 },
    ['Imp']              = { 1.000, 1.250, 1.000, 0.000, 1.125, 1.000, 1.000, 1.000, 1.000, 1.000, 1.125, 0.875 },
    ['Infidel']          = { 1.000, 1.000, 1.000, 0.000, 0.625, 1.000, 1.125, 1.000, 1.000, 1.250, 1.125, 1.125 },
    ['Initiate']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 0.875, 1.000, 1.000, 1.000, 0.875, 1.000 },
    ['Instigator']       = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 0.875, 1.000, 1.000, 1.000, 0.875, 1.000 },
    ['Ishum']            = { 1.000, 1.000, 1.000, 0.000, 1.250, 0.500, 0.500, 0.500, 0.500, 0.500, 0.500, 0.500 },
    ['Jagil']            = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.500, 1.250, 1.250, 1.500, 0.375, 1.250, 1.250 },
    ['Karakul']          = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Korrigan']         = { 1.000, 1.250, 1.000, 1.000, 1.500, 1.500, 1.250, 1.000, 1.500, 1.000, 1.000, 1.500 },
    ['Kraken']           = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.500, 1.250, 1.250, 1.500, 0.500, 1.250, 1.250 },
    ['Kuk']              = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Kurmajara']        = { 1.000, 1.000, 1.000, 0.000, 0.500, 0.875, 0.500, 0.250, 0.250, 0.500, 1.000, 1.000 },
    ['Kusarikku']        = { 1.000, 1.000, 1.000, 0.000, 0.750, 1.250, 1.125, 1.125, 1.125, 1.125, 0.750, 1.125 },
    ['Lamia']            = { 1.000, 1.000, 1.000, 0.000, 1.125, 1.250, 1.125, 1.125, 1.250, 0.625, 1.250, 0.750 },
    ['Langmeidong']      = { 0.750, 1.250, 0.750, 0.000, 0.875, 1.500, 0.500, 0.875, 0.875, 0.875, 0.875, 0.875 },
    ['Leech']            = { 1.000, 1.000, 0.750, 0.000, 1.250, 1.250, 1.000, 1.000, 1.000, 0.500, 1.500, 0.750 },
    ['Leopard']          = { 1.000, 1.000, 1.000, 1.000, 1.000, 1.125, 1.125, 1.250, 0.625, 1.125, 1.125, 1.125 },
    ['Leucippe']         = { 1.000, 1.250, 1.000, 0.000, 1.000, 1.125, 1.250, 1.000, 1.250, 1.000, 1.250, 0.500 },
    ['Lizard']           = { 1.000, 1.000, 1.000, 1.000, 1.000, 1.500, 1.500, 1.000, 1.000, 1.250, 1.250, 1.250 },
    ['Lotanu']           = { 1.000, 1.000, 1.000, 0.000, 0.875, 0.875, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Lyricist']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Magus']            = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Mamool']           = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 0.750, 1.000, 1.125, 1.000, 1.000, 1.125 },
    ['Man-kheper-re']    = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.250, 1.000 },
    ['Magic Pot']        = { 1.000, 1.000, 1.375, 0.000, 0.500, 0.500, 0.500, 0.500, 0.500, 0.500, 0.500, 0.500 },
    ['Mandragora']       = { 1.000, 1.250, 1.000, 1.000, 1.500, 1.500, 1.500, 1.000, 1.500, 1.000, 1.000, 1.500 },
    ['Manticore']        = { 1.000, 1.000, 1.000, 0.000, 0.500, 1.250, 0.500, 1.250, 1.250, 1.500, 1.000, 1.000 },
    ['Marauder']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Marid']            = { 1.000, 1.000, 1.000, 1.000, 1.000, 1.125, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Marksman']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.125, 0.500, 1.125, 0.625 },
    ['Marquess']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 0.875, 1.000, 1.000, 1.000, 0.875, 1.000 },
    ['Maverick Maude']   = { 1.000, 1.000, 1.000, 0.000, 1.500, 1.250, 1.250, 1.250, 1.250, 0.500, 1.250, 0.500 },
    ['Megaera']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.250, 0.875, 1.000, 1.000, 1.000, 1.000 },
    ['Mimic']            = { 0.500, 0.500, 0.500, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 0.875, 1.125 },
    ['Monarch']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.125, 0.500, 1.125, 0.625 },
    ['Morbol']           = { 1.000, 1.000, 1.000, 0.000, 1.500, 1.250, 1.250, 1.250, 1.250, 0.500, 1.250, 0.500 },
    ['Nerites']          = { 1.000, 1.000, 1.000, 0.000, 1.250, 1.500, 1.250, 1.250, 1.500, 0.750, 1.250, 1.250 },
    ['Opo-opo']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Phalanx']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 0.875, 1.000, 1.000, 1.000, 0.875, 1.000 },
    ['Physis']           = { 1.000, 1.000, 1.000, 0.000, 1.500, 1.250, 1.250, 1.250, 1.250, 0.500, 1.250, 0.500 },
    ['Pilferer']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 0.875, 1.000, 1.000, 1.000, 0.875, 1.000 },
    ['Pillager']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Praetor']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 0.875, 1.000, 1.000, 1.000, 0.875, 1.000 },
    ['Ptelea']           = { 1.000, 1.000, 1.000, 0.000, 1.500, 1.250, 1.250, 1.000, 1.250, 1.000, 1.000, 1.500 },
    ['Ptesan Wi']        = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.125, 1.000, 1.000 },
    ['Pugil']            = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.500, 1.250, 1.250, 1.500, 0.375, 1.250, 1.250 },
    ['Pugilist']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.250, 1.250, 1.250, 1.500, 1.250, 1.250 },
    ['Puk']              = { 1.000, 1.125, 1.000, 1.000, 1.000, 1.125, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Qutrub']           = { 2.000, 2.000, 2.000, 0.000, 1.500, 0.500, 1.125, 0.875, 1.125, 1.125, 1.250, 0.500 },
    ['Rabblerouser']     = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.125, 0.500, 1.125, 0.625 },
    ['Ram']              = { 1.000, 1.000, 1.000, 0.000, 1.125, 0.875, 1.125, 1.125, 1.250, 1.250, 1.125, 1.125 },
    ['Raptor']           = { 1.000, 1.000, 1.000, 1.000, 0.875, 1.000, 1.000, 1.000, 1.000, 1.250, 1.000, 1.000 },
    ['Rarab']            = { 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.250, 1.250, 1.000, 1.250 },
    ['Ravager']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Renegade']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.250, 1.250, 1.250, 1.500, 1.250, 1.250 },
    ['Ritualist']        = { 1.000, 1.000, 1.000, 0.000, 0.625, 1.000, 1.125, 1.000, 1.000, 1.250, 1.125, 1.125 },
    ['Roc']              = { 0.750, 1.250, 0.750, 0.000, 0.875, 1.500, 0.500, 0.875, 0.875, 0.875, 0.875, 0.875 },
    ['Sabotender']       = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 0.500, 0.875, 1.250 },
    ['Sahagin']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.250, 0.500, 1.000, 1.000 },
    ['Salmandra']        = { 1.000, 1.000, 1.000, 0.000, 1.125, 1.250, 0.750, 0.750, 1.125, 1.250, 1.125, 1.125 },
    ['Samurai']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Sapling']          = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 0.875, 1.250 },
    ['Scallywag']        = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.125, 0.500, 1.125, 0.625 },
    ['Scorpion']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 0.875, 1.250, 0.875 },
    ['Shara']            = { 1.000, 1.000, 1.000, 0.000, 1.250, 0.875, 0.875, 0.875, 0.875, 0.875, 1.250, 0.875 },
    ['Sharpshooter']     = { 1.000, 1.000, 1.000, 0.000, 0.625, 1.000, 1.125, 1.000, 1.000, 1.250, 1.125, 1.125 },
    ['Sheep']            = { 1.000, 1.000, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Shieldsaint']      = { 1.000, 1.000, 1.000, 0.000, 0.625, 1.000, 1.125, 1.000, 1.000, 1.250, 1.125, 1.125 },
    ['Shinobi']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Simir']            = { 1.000, 1.250, 1.000, 0.000, 0.875, 1.000, 0.500, 0.875, 0.875, 0.875, 1.000, 0.875 },
    ['Skeleton']         = { 0.875, 0.500, 1.250, 0.000, 1.500, 1.000, 1.250, 1.250, 1.250, 1.250, 1.500, 0.500 },
    ['Slime']            = { 0.500, 0.500, 0.250, 0.000, 1.500, 1.250, 1.250, 1.250, 1.250, 1.250, 1.250, 1.250 },
    ['Soulflayer']       = { 1.000, 1.000, 1.000, 0.000, 1.000, 0.750, 1.000, 1.000, 1.000, 0.275, 1.125, 0.125 },
    ['Spider']           = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.500, 1.000, 1.000, 1.125, 1.125, 1.000, 1.000 },
    ['Spinner']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.500, 1.000, 1.000, 1.125, 1.125, 1.000, 1.000 },
    ['Spiritualist']     = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Spyrysyon']        = { 1.000, 1.000, 1.000, 0.000, 1.125, 0.500, 1.000, 1.000, 1.000, 1.000, 1.125, 0.500 },
    ['Squire']           = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Tabitjet']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.250, 1.000, 1.000, 1.000, 0.875, 1.250, 0.875 },
    ['Taniwha']          = { 1.000, 1.000, 1.000, 0.000, 1.250, 1.500, 1.250, 1.250, 1.500, 0.500, 1.250, 1.250 },
    ['Taurus']           = { 1.000, 1.000, 1.375, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.250, 1.000 },
    ['Thaumaturge']      = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.250, 1.250, 1.250, 1.500, 1.250, 1.250 },
    ['Tiger']            = { 1.000, 1.000, 1.000, 0.000, 1.250, 0.875, 1.000, 1.000, 1.250, 1.000, 1.000, 1.000 },
    ['Tipuli']           = { 1.000, 1.250, 1.000, 0.000, 1.000, 1.250, 0.875, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Treant']           = { 1.000, 1.000, 1.000, 1.000, 1.500, 1.250, 1.250, 1.000, 1.250, 1.000, 1.000, 1.500 },
    ['Tripix']           = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.250, 1.000 },
    ['Troll']            = { 1.000, 1.000, 1.000, 0.000, 0.750, 1.000, 1.125, 1.000, 1.000, 1.000, 1.125, 1.125 },
    ['Uragnite']         = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Villifier']        = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.250, 1.250, 1.250, 1.500, 1.250, 1.250 },
    ['Viscount']         = { 1.000, 1.000, 1.000, 0.000, 0.625, 1.000, 1.125, 1.000, 1.000, 1.250, 1.125, 1.125 },
    ['Vizier']           = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.125, 0.500, 1.125, 0.625 },
    ['Vulture']          = { 1.000, 1.250, 1.000, 1.000, 1.250, 1.500, 1.000, 1.000, 1.250, 1.250, 1.250, 1.250 },
    ['Wamoura']          = { 1.000, 1.000, 1.000, 1.000, 0.500, 1.125, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Wamouracampa']     = { 1.000, 1.000, 1.000, 1.000, 0.875, 1.125, 1.000, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Wasp']             = { 1.000, 1.250, 1.000, 1.000, 1.250, 1.500, 0.750, 1.250, 1.250, 1.250, 1.250, 1.250 },
    ['Wayra Tata']       = { 1.125, 0.875, 0.875, 0.000, 0.625, 0.625, 0.625, 1.000, 1.000, 1.000, 1.000, 1.000 },
    ['Weapon']           = { 1.000, 1.000, 1.000, 0.000, 1.250, 0.875, 0.875, 0.875, 0.875, 0.875, 1.250, 0.875 },
    ['Worm']             = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.000, 1.125, 0.875, 1.000, 1.000, 1.250, 0.875 },
    ['Wyvern']           = { 1.000, 1.000, 1.000, 1.000, 0.500, 1.000, 0.875, 1.000, 1.000, 1.000, 0.375, 1.250 },
    ['Yojimbo']          = { 1.000, 1.000, 1.000, 0.000, 1.000, 1.125, 1.000, 1.000, 1.125, 0.500, 1.125, 0.625 },
    ['Zacatzontli']      = { 0.750, 1.250, 0.750, 0.000, 0.875, 1.500, 0.500, 0.875, 0.875, 0.875, 0.875, 0.875 },
    ['Ziz']              = { 1.000, 1.000, 1.000, 1.000, 1.000, 1.250, 1.250, 0.875, 1.000, 1.000, 1.000, 1.000 },
};

-- { type, Odyssey bonus, families }
local TYPES = {
    { 'Amorph', 'Magic', { 'Allergorhai', 'Bes', 'Black Pudding', 'Clot', 'Flan', 'Gloios', 'Hecteyes', 'Leech', 'Slime', 'Worm' } },
    { 'Aquan', 'Slashing', { 'Brachys', 'Crab', 'Fish', 'Jagil', 'Kraken', 'Nerites', 'Pugil', 'Taniwha', 'Uragnite' } },
    { 'Arcana', 'Piercing', { 'Bendigeidfran', 'Bomb', 'Bygul', 'Cluster', 'Evil Weapon', 'Fornax', 'Giant', 'Harpe', 'Ishum', 'Magic Pot', 'Mimic', 'Shara', 'Weapon' } },
    { 'Beast', 'Piercing', { 'Ailuros', 'Asena', 'Buffalo', 'Bugard', 'Chnubis', 'Coeurl', 'Dabbat al-Ard', 'Dhalmel', 'Karakul', 'Kusarikku', 'Leopard', 'Manticore', 'Marid', 'Opo-opo', 'Ptesan Wi', 'Ram', 'Rarab', 'Sheep', 'Tiger' } },
    { 'Bird', 'Blunt', { 'Aegypius', 'Apkallu', 'Bat', 'Bats', 'Bigbird', 'Colibri', 'Cockatrice', 'Gandji', 'Langmeidong', 'Leucippe', 'Megaera', 'Roc', 'Simir', 'Vulture', 'Zacatzontli', 'Ziz' } },
    { 'Demon', 'Piercing', { 'Ahriman', 'Chaos Steward', 'Imp', 'Soulflayer', 'Taurus' } },
    { 'Dragon', 'Blunt', { 'Azdaha', 'Dahak', 'Drake', 'Kuk', 'Lotanu', 'Puk', 'Wayra Tata', 'Wyvern' } },
    { 'Lizard', 'Blunt', { 'Eft', 'Kurmajara', 'Lizard', 'Raptor', 'Salmandra' } },
    { 'Plantoid', 'Magic', { 'Ameretat', 'Cynara', 'Damysus', 'Dione', 'Eurytus', 'Flytrap', 'Funguar', 'Goobbue', 'Korrigan', 'Mandragora', 'Maverick Maude', 'Morbol', 'Physis', 'Ptelea', 'Sabotender', 'Sapling', 'Treant' } },
    { 'Undead', 'Slashing', { 'Bhoot', 'Corse', 'Count Malefis', 'Doom Toad', 'Draugar', 'Ghost', 'Ghoul', 'Gravehaunter', 'Hound', 'Qutrub', 'Skeleton', 'Spyrysyon' } },
    { 'Vermin', 'Magic', { 'Akidu', 'Beetle', 'Chelamma', 'Chigoe', 'Crawler', 'Damselfly', 'Defoliator', 'Diremite', 'Eruca', 'Fly', 'Gaganbo', 'Man-kheper-re', 'Scorpion', 'Spider', 'Spinner', 'Tabitjet', 'Tipuli', 'Wamoura', 'Wamouracampa', 'Wasp' } },
    { 'Goblin', 'Unknown', { 'Tripix' } },
    { 'Orc', 'Unknown', { 'Archer', 'Black Belt', 'Crusader', 'Fighter', 'Pugilist', 'Renegade', 'Thaumaturge', 'Villifier' } },
    { 'Yagudo', 'Unknown', { 'Archon', 'Bruiser', 'Chirurgeon', 'Lyricist', 'Magus', 'Samurai', 'Shinobi', 'Spiritualist' } },
    { 'Quadav', 'Unknown', { 'Champion', 'Cleric', 'Enchanter', 'Evoker', 'Marauder', 'Pillager', 'Ravager', 'Squire' } },
    { 'Antica', 'Blunt', { 'Apollinaris VII-II', 'Cleaver', 'Culler', 'Errant', 'Magister', 'Man-at-Arms', 'Soldier', 'Swiftcaster', 'Warden' } },
    { 'Sahagin', 'Piercing', { 'Chemister', 'Dragonmaster', 'Healer', 'Lancer', 'Mendicant', 'Muse', 'Stoicist', 'Tamer' } },
    { 'Tonberry', 'Slashing', { 'Agent', 'Assassin', 'Channeler', 'Fleet-footed Lokberry', 'Hexer', 'Kunoichi', 'Pickpocket', 'Rogue', 'Spy' } },
    { 'Mamool', 'Piercing', { 'Cleric', 'Heretic', 'Initiate', 'Instigator', 'Marquess', 'Phalanx', 'Pilferer', 'Praetor' } },
    { 'Troll', 'Blunt', { 'Clearmind', 'Defender', 'Footsoldier', 'Infidel', 'Ritualist', 'Sharpshooter', 'Shieldsaint', 'Viscount' } },
    { 'Lamia', 'Slashing', { 'Adjudicator', 'Dignitary', 'Marksman', 'Monarch', 'Rabblerouser', 'Scallywag', 'Vizier', 'Yojimbo' } },
};

local WEAPONS = { { 'Slashing', 'Slash' }, { 'Piercing', 'Pierce' }, { 'Blunt', 'Blunt' } };
-- Elements in RES order (5-12): goomui's element names (theme.ELEMENT_ORDER) and the row's labels.
local ELEMENTS = { { 'Fire', 'Fi' }, { 'Ice', 'Ic' }, { 'Wind', 'Wi' }, { 'Earth', 'Ea' },
    { 'Thunder', 'Th' }, { 'Water', 'Wa' }, { 'Light', 'Li' }, { 'Dark', 'Da' } };

-- sheolhelper's colours, softened; DIM for an exact 100.
local GOOD, BAD, PLAIN, DIM = { 0.40, 1.0, 0.40, 1.0 }, { 1.0, 0.40, 0.40, 1.0 }, { 1.0, 1.0, 1.0, 1.0 },
    { 0.58, 0.61, 0.66, 1.0 };

local FAMILY = {}; -- family -> its TYPES entry
for _, t in ipairs(TYPES) do
    for _, f in ipairs(t[3]) do FAMILY[f] = FAMILY[f] or t; end
end
for _, t in ipairs(TYPES) do
    if (t[1] == 'Mamool') then FAMILY.Cleric = t; end
end

local function pct(v) return tostring(math.floor(v * 100 + 0.5)); end

-- The row for a mob name, or nil: { type = 'Aquan', w = { { 'Slash', '50', colour }, x3 },
-- e = { { 'Fi', '100', colour, 'Fire' }, x8 }, joke = true when Cruel Joke can land }.
local function build(name, zone)
    if (name:find('Halo', 1, true)) then return nil; end
    local family = name:match('^Nostos (.+)$') or name:match('^Agon (.+)$');
    if (family == nil) then
        if (not ODYSSEY[zone]) then return nil; end
        family = name;
    end
    local res, t = RES[family], FAMILY[family];
    if (res == nil or t == nil) then return nil; end
    local bonus = t[2];
    local out = { type = t[1], w = {}, e = {}, joke = (res[4] ~= 0) };
    for i, w in ipairs(WEAPONS) do
        local v = (w[1] == bonus) and (res[i] - 0.5) or res[i];
        out.w[i] = { w[2], pct(v), (v > 1) and GOOD or (v < 1) and BAD or DIM };
    end
    local best = 0;
    for i = 5, 12 do
        local v = (bonus == 'Magic') and (res[i] - 0.5) or res[i];
        if (v > best) then best = v; end
    end
    for i, e in ipairs(ELEMENTS) do
        local v = (bonus == 'Magic') and (res[i + 4] - 0.5) or res[i + 4];
        out.e[i] = { e[2], pct(v), (v == best and v > 1) and GOOD or (v > 1) and PLAIN or (v < 1) and BAD or DIM, e[1] };
    end
    return out;
end

local last = { name = nil, zone = -1, out = nil };

-- The row for the target's name (rebuilt when the name or zone changes), or nil.
function M.get(name)
    if (name == nil or name == '') then return nil; end
    local zone = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);
    if (name ~= last.name or zone ~= last.zone) then
        last.name, last.zone, last.out = name, zone, build(name, zone);
    end
    return last.out;
end

return M;

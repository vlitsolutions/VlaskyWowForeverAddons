#!/usr/bin/env python3
"""List every global each addon file reads or writes, from real Lua 5.1 bytecode.

    python3 tools/test/globals_check.py          # fails on unexpected globals
    python3 tools/test/globals_check.py --all    # print every global read, by file

Each file is compiled by Lua 5.1 (via lupa) and dumped with string.dump; the
GETGLOBAL / SETGLOBAL instructions are then read out of the bytecode. This catches
typos in branches the scenario tests never execute. Names that are not in
KNOWN_GLOBALS are reported so they can be checked against the client's API.
"""
import pathlib
import re
import struct
import sys

from lupa import lua51

ROOT = pathlib.Path(__file__).resolve().parents[2]
ADDON = "HCraft"
ADDON_DIR = ROOT / ADDON

GETGLOBAL, SETGLOBAL = 5, 7

LUA_GLOBALS = set("""
assert error ipairs next pairs pcall print rawequal rawget rawset select setmetatable getmetatable
tonumber tostring type unpack xpcall math string table coroutine _G loadstring
bit date time strsplit strjoin strtrim strmatch strfind format gsub tinsert tremove wipe sort floor ceil max min abs
""".split())

# WoW client API, frames and constants the addon is expected to use
WOW_GLOBALS = set("""
C_AddOns C_AuctionHouse C_Container C_CurrencyInfo C_DateAndTime C_Item C_Map C_MerchantFrame C_QuestLog
C_Reputation C_Timer C_TooltipInfo C_XMLUtil C_RestrictedActions C_Seasons C_GameRules
CreateFrame UIParent Minimap GameTooltip UISpecialFrames SlashCmdList Enum
GetServerTime GetTime GetMoney GetRealmName GetNormalizedRealmName GetRealZoneText GetZoneText GetSubZoneText
UnitFactionGroup UnitName UnitGUID UnitLevel GetQuestID GetNumQuestRewards GetQuestItemLink GetNumQuestChoices GetQuestReward
GetQuestItemInfo GetTitleText GetNumQuestLogRewards GetQuestLogRewardInfo GetNumQuestLogChoices GetQuestLogChoiceInfo
GetNumLootItems GetLootSourceInfo GetLootSlotLink GetLootSlotInfo GetMerchantNumItems GetMerchantItemLink
GetMerchantItemCostInfo GetMerchantItemCostItem GetMerchantItemInfo GetCursorPosition IsShiftKeyDown IsControlKeyDown
IsAltKeyDown securecallfunction issecretvalue hooksecurefunction GetBuildInfo PlaySound
ChatEdit_InsertLink ChatFrame_OpenChat DEFAULT_CHAT_FRAME HandleModifiedItemClick
PanelTemplates_TabResize PanelTemplates_SelectTab PanelTemplates_DeselectTab PanelTemplates_SetTab
AuctionHouseFrame AuctionFrame MerchantFrame WorldMapFrame
NUM_BAG_SLOTS NUM_TOTAL_EQUIPPED_BAG_SLOTS BACKPACK_CONTAINER ITEM_REQ_REPUTATION ITEM_MIN_SKILL ITEM_SPELL_KNOWN
GOLD_AMOUNT_TEXTURE SILVER_AMOUNT_TEXTURE COPPER_AMOUNT_TEXTURE UNKNOWN
FACTION_STANDING_LABEL1 FACTION_STANDING_LABEL2 FACTION_STANDING_LABEL3 FACTION_STANDING_LABEL4
FACTION_STANDING_LABEL5 FACTION_STANDING_LABEL6 FACTION_STANDING_LABEL7 FACTION_STANDING_LABEL8
GetCoinTextureString GetMoneyString UiMapPoint C_SuperTrack ChatFrameUtil
TooltipDataProcessor ItemRefTooltip C_UI ReloadUI WOW_PROJECT_ID GetLocale debugstack geterrorhandler AuctionHouseFrameDisplayMode PanelTemplates_SetTab
C_TradeSkillUI ITEM_REQ_SKILL ITEM_MIN_LEVEL ITEM_SPELL_TRIGGER_ONUSE SPELL_REAGENTS RETRIEVING_ITEM_INFO SELL_PRICE C_Spell
""".split())

# legacy or optional names: only ever read as a guarded fallback (`X and X()` / `A or X`)
OPTIONAL_GLOBALS = set("""
GetAddOnMetadata GetQuestResetTime GetItemInfo GetItemIcon GetItemCount GetFactionInfoByID GetMinimapShape debug
GetItemInfoInstant GetItemSpell ChatEdit_GetActiveWindow GetSpellInfo issecurevariable
""".split())

# globals the addon owns
OWN = re.compile(r"^(HCraft\w*|SLASH_HCRAFT\d+)$")

KNOWN_GLOBALS = LUA_GLOBALS | WOW_GLOBALS | OPTIONAL_GLOBALS


class Reader:
    def __init__(self, data):
        self.d, self.p = data, 0
        assert data[:4] == b"\x1bLua" and data[4] == 0x51, "not Lua 5.1 bytecode"
        self.little = data[6] == 1
        self.int_size, self.size_t, self.ins_size, self.num_size = data[7], data[8], data[9], data[10]
        self.p = 12

    def byte(self):
        b = self.d[self.p]
        self.p += 1
        return b

    def uint(self, size):
        v = int.from_bytes(self.d[self.p:self.p + size], "little" if self.little else "big")
        self.p += size
        return v

    def int(self):
        return self.uint(self.int_size)

    def string(self):
        n = self.uint(self.size_t)
        if n == 0:
            return None
        s = self.d[self.p:self.p + n - 1]
        self.p += n
        return s.decode("utf-8", "replace")

    def function(self, out):
        self.string()                      # source
        self.int(); self.int()             # linedefined, lastlinedefined
        self.byte(); self.byte(); self.byte(); self.byte()
        code = [self.uint(self.ins_size) for _ in range(self.int())]
        consts = []
        for _ in range(self.int()):
            t = self.byte()
            if t == 0:
                consts.append(None)
            elif t == 1:
                consts.append(bool(self.byte()))
            elif t == 3:
                fmt = "<d" if self.little else ">d"
                consts.append(struct.unpack(fmt, self.d[self.p:self.p + self.num_size])[0])
                self.p += self.num_size
            elif t == 4:
                consts.append(self.string())
            else:
                raise ValueError(f"unknown constant type {t}")
        for _ in range(self.int()):
            self.function(out)
        lines = [self.int() for _ in range(self.int())]
        for _ in range(self.int()):
            self.string(); self.int(); self.int()
        for _ in range(self.int()):
            self.string()
        for pc, ins in enumerate(code):
            op = ins & 0x3F
            if op in (GETGLOBAL, SETGLOBAL):
                bx = (ins >> 14) & 0x3FFFF
                out.append(("set" if op == SETGLOBAL else "get", consts[bx], lines[pc] if pc < len(lines) else 0))


def toc_files():
    files = []
    for raw in (ADDON_DIR / f"{ADDON}.toc").read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line and not line.startswith("#"):
            files.append(re.sub(r"\s*\[[^\]]*\]", "", line).replace("\\", "/"))
    return files


def main():
    show_all = "--all" in sys.argv
    lua = lua51.LuaRuntime(unpack_returned_tuples=True, encoding=None)
    dump = lua.eval("function(code, name) local f = assert(loadstring(code, '@' .. name)) return string.dump(f) end")
    problems = 0
    every = {}
    for rel in toc_files():
        code = (ADDON_DIR / rel).read_bytes()
        refs = []
        Reader(bytes(dump(code, rel.encode()))).function(refs)
        for kind, name, line in refs:
            every.setdefault(name, []).append(f"{rel}:{line}")
            if kind == "set" and not OWN.match(name):
                print(f"WRITE  {rel}:{line}  {name}")
                problems += 1
            elif kind == "get" and name not in KNOWN_GLOBALS and not OWN.match(name):
                print(f"READ   {rel}:{line}  {name}   (not in the known API list: check it)")
                problems += 1
    if show_all:
        for name in sorted(every):
            print(f"{name:40} {len(every[name]):3}x  {every[name][0]}")
    print(f"{len(every)} distinct globals, {problems} to check")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())

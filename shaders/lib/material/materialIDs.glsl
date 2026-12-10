bool materialIsWater(uint id){return id == 1000;}
#define MATERIAL_WATER 1000
bool materialIsFoliage(uint id){return id == 1001 || id == 1002 || id == 1003 || id == 1004 || id == 1005;}
bool materialIsLeaves(uint id){return id == 1001 || id == 1002;}
bool materialIsFull_Sway(uint id){return id == 1001 || id == 1002;}
bool materialIsLower_Sway(uint id){return id == 1002 || id == 1003 || id == 1004;}
bool materialLetsLightThrough(uint id){return id == 1004 || id == 1007 || id == 1018;}
bool materialIsIron(uint id){return id == 1006 || id == 1007;}
bool materialIsGold(uint id){return id == 1008;}
#define MATERIAL_GOLD 1008
bool materialIsCopper(uint id){return id == 1009;}
#define MATERIAL_COPPER 1009
bool materialIsObsidian(uint id){return id == 1010;}
#define MATERIAL_OBSIDIAN 1010
bool materialIsDiamond(uint id){return id == 1011;}
#define MATERIAL_DIAMOND 1011
bool materialIsIce(uint id){return id == 1012;}
#define MATERIAL_ICE 1012
bool materialIsEndPortal(uint id){return id == 1013;}
#define MATERIAL_END_PORTAL 1013
bool materialIsTintedGlass(uint id){return id == 1014;}
#define MATERIAL_TINTED_GLASS 1014
bool materialIsGlass(uint id){return id == 1014 || id == 1017;}
bool materialIsWool(uint id){return id == 1015;}
#define MATERIAL_WOOL 1015
bool materialIsSand(uint id){return id == 1016;}
#define MATERIAL_SAND 1016

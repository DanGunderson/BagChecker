// BagChecker item database generator (dev-only).
// Decodes ItemSparse.db2 + Item.db2 extracted from the local WoW: Forever
// install, keeps the item classes people stock, and writes a Lua data file
// for the BagChecker_Data load-on-demand addon. See tools/itemdb/README.md.
using System.Text;
using DBCD;
using DBCD.IO;
using DBCD.Providers;

var opts = ParseArgs(args);
string extractDir = opts.GetValueOrDefault("extract", "extract");
string defsDir = opts.GetValueOrDefault("defs", "defs");
string build = opts.GetValueOrDefault("build") ?? throw new ArgumentException("--build is required");
string hotfixArg = opts.GetValueOrDefault("hotfixes", "none");
string outPath = opts.GetValueOrDefault("out") ?? throw new ArgumentException("--out is required");
string? droppedPath = opts.GetValueOrDefault("dropped");  // optional: list dropped names for review

// Item classes to include: 0 Consumable, 5 Reagent, 7 Trade Goods.
int[] includedClasses = { 0, 5, 7 };

// Also class 12 (Quest) items that stack and aren't quest-bound: crafting
// materials and turn-ins such as Blood of Heroes, Skin of Shadow and Hakkari
// bijous. Quest-bound ones exist only during their quest, so they'd be clutter.
const int QuestClass = 12;
const int BindQuest = 4;

// Also class 15 (Miscellaneous), subclass 1 (Reagent) items that stack: class
// spell reagents such as Arcane Powder and Symbol of Kings, and some materials.
const int MiscClass = 15;
const int MiscReagent = 1;

// Useful items no rule above catches. Listed one by one because the rest of
// class 15 is mostly vendor junk.
int[] extraIds =
{
    4096,   // Coarse Gorilla Hair
    5373,   // Lucky Charm
    5530,   // Blinding Powder
    6265,   // Soul Shard (doesn't stack)
    17194,  // Holiday Spices
    17202,  // Snowball
};

// Placeholder / internal names that shouldn't be offered to players.
string[] droppedPrefixes = { "Deprecated", "DEPRECATED", "TEST", "Test ", "[PH]", "PH ", "OLD", "zzOLD", "zz", "Monster - ", "QA " };
string[] droppedFragments = { "(DNT)", "DO NOT USE", "UNUSED", "(test)", "[DNT]", "DELETE ME", "[DEP]", "(Deprecated)" };
// Word patterns for internal test items. "Test" alone is not enough: e.g.
// "High Test Eternium Fishing Line" is a real item.
var droppedPatterns = new[]
{
    @"\bTEST\b", @"\bNYI\b", @"\bTest Item\b", @"\bTesting\b", @"^\w+ Test\b(?! Eternium)",
    @" (DEPRECATED|OLD)$",
}.Select(p => new System.Text.RegularExpressions.Regex(p, System.Text.RegularExpressions.RegexOptions.CultureInvariant)).ToArray();

var dbcd = new DBCD.DBCD(new FilesystemDBCProvider(extractDir), new FilesystemDBDProvider(defsDir));
var sparse = dbcd.Load("ItemSparse", build);
var item = dbcd.Load("Item", build);

string hotfixNote = "none";
if (hotfixArg != "none")
{
    if (!File.Exists(hotfixArg))
        throw new FileNotFoundException("hotfix cache not found", hotfixArg);
    var hotfixes = new HotfixReader(hotfixArg);
    sparse.ApplyingHotfixes(hotfixes);
    item.ApplyingHotfixes(hotfixes);
    hotfixNote = $"DBCache.bin, {new FileInfo(hotfixArg).Length} bytes, modified {File.GetLastWriteTimeUtc(hotfixArg):yyyy-MM-dd HH:mm} UTC";
}

// Collect (name, id) for included classes, dropping placeholders.
var entries = new List<(string Name, int Id, bool Quest)>();
var droppedNames = new List<string>();
foreach (var kv in (IEnumerable<KeyValuePair<int, DBCDRow>>)item)
{
    int classId = Convert.ToInt32(kv.Value["ClassID"]);
    bool quest = classId == QuestClass;
    bool extra = Array.IndexOf(extraIds, kv.Key) >= 0;
    bool miscReagent = classId == MiscClass && Convert.ToInt32(kv.Value["SubclassID"]) == MiscReagent;
    if (!quest && !miscReagent && !extra && Array.IndexOf(includedClasses, classId) < 0) continue;
    if (!sparse.TryGetValue(kv.Key, out var s)) continue;
    if (quest && (Convert.ToInt32(s["Stackable"]) <= 1 || Convert.ToInt32(s["Bonding"]) == BindQuest)) continue;
    if (miscReagent && !extra && Convert.ToInt32(s["Stackable"]) <= 1) continue;
    var name = ((string)s["Display_lang"]).Trim();
    if (name.Length == 0) continue;
    if (droppedPrefixes.Any(p => name.StartsWith(p, StringComparison.Ordinal))
        || droppedFragments.Any(f => name.Contains(f, StringComparison.OrdinalIgnoreCase))
        || droppedPatterns.Any(rx => rx.IsMatch(name)))
    {
        droppedNames.Add($"{kv.Key}\t{name}");
        continue;
    }
    entries.Add((name, kv.Key, quest));
}

// A listed ID that's gone means the game data changed: say so, don't skip it quietly.
foreach (var id in extraIds.Where(id => !entries.Any(e => e.Id == id)))
    Console.Error.WriteLine($"warning: extra item {id} not found in the game data");

// Group by lowercase name. Lua's string.lower only folds ASCII, so we do
// the same, and sort by raw UTF-8 bytes to match Lua string comparison.
// A quest item never takes over as the primary ID of a same-named regular item.
var groups = entries
    .GroupBy(e => AsciiLower(e.Name))
    .Select(g =>
    {
        var ids = g.OrderBy(e => e.Quest).ThenByDescending(e => e.Id).Select(e => e.Id).ToList();
        // Display name: the one used by the primary ID.
        var display = g.First(e => e.Id == ids[0]).Name;
        return (Key: g.Key, Display: display, Ids: ids);
    })
    .OrderBy(g => Encoding.UTF8.GetBytes(g.Key), ByteComparer.Instance)
    .ToList();

var sb = new StringBuilder();
sb.Append("-- BagChecker item database. GENERATED by tools/itemdb — do not edit by hand.\n");
sb.Append($"-- Source: World of Warcraft: Forever, build {build}\n");
sb.Append($"-- Hotfixes: {hotfixNote}\n");
sb.Append("-- Classes: 0 Consumable, 5 Reagent, 7 Trade Goods, and stackable,\n-- not quest-bound items from 12 Quest, stackable reagents from 15\n-- Miscellaneous, and a few items listed by ID\n");
sb.Append($"-- Names: {groups.Count}, item IDs: {entries.Count}\n");
sb.Append("--\n");
sb.Append("-- names[i] is the lowercase (ASCII-folded) name, sorted by byte value, for\n");
sb.Append("-- binary search; display[i] is the in-game spelling; ids[i] is the primary\n");
sb.Append("-- item ID (the highest, regular items before quest items); alts[i], when\n-- present, lists other IDs with that name.\n");
sb.Append("BagChecker_ItemDB = {\n");
sb.Append($"    build = \"{build}\",\n");
sb.Append("    names = {\n");
foreach (var g in groups) sb.Append("        ").Append(LuaString(g.Key)).Append(",\n");
sb.Append("    },\n");
sb.Append("    display = {\n");
foreach (var g in groups) sb.Append("        ").Append(LuaString(g.Display)).Append(",\n");
sb.Append("    },\n");
sb.Append("    ids = {\n");
for (int i = 0; i < groups.Count; i += 10)
{
    sb.Append("        ");
    sb.Append(string.Join(", ", groups.Skip(i).Take(10).Select(g => g.Ids[0])));
    sb.Append(",\n");
}
sb.Append("    },\n");
sb.Append("    alts = {\n");
for (int i = 0; i < groups.Count; i++)
{
    if (groups[i].Ids.Count > 1)
        sb.Append($"        [{i + 1}] = {{ {string.Join(", ", groups[i].Ids.Skip(1))} }},\n");
}
sb.Append("    },\n");
sb.Append("}\n");

Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(outPath))!);
// Write with "\n" line endings and no BOM so output is byte-identical across runs.
File.WriteAllText(outPath, sb.ToString(), new UTF8Encoding(false));

int dupNames = groups.Count(g => g.Ids.Count > 1);
if (droppedPath != null)
    File.WriteAllLines(droppedPath, droppedNames.OrderBy(n => n, StringComparer.Ordinal));
Console.WriteLine($"wrote {outPath}: {groups.Count} names, {entries.Count} item IDs, " +
    $"{dupNames} names with alternates, {droppedNames.Count} placeholder names dropped, {new FileInfo(outPath).Length} bytes");

static string AsciiLower(string s)
{
    var chars = s.ToCharArray();
    for (int i = 0; i < chars.Length; i++)
        if (chars[i] >= 'A' && chars[i] <= 'Z') chars[i] = (char)(chars[i] + 32);
    return new string(chars);
}

static string LuaString(string s)
{
    var sb = new StringBuilder("\"");
    foreach (var c in s)
    {
        switch (c)
        {
            case '\\': sb.Append("\\\\"); break;
            case '"': sb.Append("\\\""); break;
            case '\n': sb.Append("\\n"); break;
            case '\r': sb.Append("\\r"); break;
            default:
                if (c < 0x20) sb.Append($"\\{(int)c:D3}"); else sb.Append(c);
                break;
        }
    }
    return sb.Append('"').ToString();
}

static Dictionary<string, string> ParseArgs(string[] args)
{
    var d = new Dictionary<string, string>();
    for (int i = 0; i < args.Length - 1; i += 2)
    {
        if (!args[i].StartsWith("--")) throw new ArgumentException($"unexpected argument {args[i]}");
        d[args[i][2..]] = args[i + 1];
    }
    return d;
}

sealed class ByteComparer : IComparer<byte[]>
{
    public static readonly ByteComparer Instance = new();
    public int Compare(byte[]? a, byte[]? b)
    {
        int n = Math.Min(a!.Length, b!.Length);
        for (int i = 0; i < n; i++)
            if (a[i] != b[i]) return a[i].CompareTo(b[i]);
        return a.Length.CompareTo(b.Length);
    }
}

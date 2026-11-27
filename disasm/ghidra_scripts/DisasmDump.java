import ghidra.app.script.GhidraScript;
import ghidra.program.model.address.*;
import ghidra.program.model.listing.*;
import ghidra.program.model.mem.*;
import ghidra.program.model.symbol.*;
import java.io.*;

// Disassemble from start + every JMP-table entry, then dump listing to file given as arg 0.
public class DisasmDump extends GhidraScript {
  public void run() throws Exception {
    String out = getScriptArgs()[0];
    Memory mem = currentProgram.getMemory();
    Address min = null;
    for (MemoryBlock b : mem.getBlocks()) { println("block " + b.getName() + " " + b.getStart() + "-" + b.getEnd() + " init=" + b.isInitialized()); if (b.isInitialized() && min == null) min = b.getStart(); }
    long base = min.getOffset();
    disassemble(min);
    createFunction(min, "entry");
    // consecutive JMP abs table at start
    Address a = min;
    int n = 0;
    while ((mem.getByte(a) & 0xff) == 0x4C && n < 128) {
      int lo = mem.getByte(a.add(1)) & 0xff, hi = mem.getByte(a.add(2)) & 0xff;
      Address t = toAddr((hi << 8) | lo); disassemble(a);
      if (mem.contains(t)) { disassemble(t); createFunction(t, String.format("fn_%04X", t.getOffset())); }
      a = a.add(3); n++;
    }
    println("jump table entries: " + n);
    for (String ln : java.nio.file.Files.readAllLines(java.nio.file.Paths.get("D:/MSX/__work/_spacetaxi/disasm/ghidra_scripts/c64map.txt"))) {
      String[] p = ln.trim().split(" ");
      if (p.length < 2) continue;
      try { currentProgram.getSymbolTable().createLabel(toAddr(Long.parseLong(p[0],16)), p[1], ghidra.program.model.symbol.SourceType.USER_DEFINED); } catch (Exception e) { println("skip " + ln + " " + e); }
    }
    for (String ln : java.nio.file.Files.readAllLines(java.nio.file.Paths.get("D:/MSX/__work/_spacetaxi/disasm/ghidra_scripts/vars.txt"))) {
      String[] p = ln.trim().split(" ");
      if (p.length < 2) continue;
      try { currentProgram.getSymbolTable().createLabel(toAddr(Long.parseLong(p[0],16)), p[1], SourceType.USER_DEFINED); } catch (Exception e) { println("skip " + ln); }
    }
    String ef = getScriptArgs().length > 1 ? getScriptArgs()[1] : "D:/MSX/__work/_spacetaxi/disasm/ghidra_scripts/entries.txt";
    if (base == 0x4000 || getScriptArgs().length > 1) for (String ln : java.nio.file.Files.readAllLines(java.nio.file.Paths.get(ef))) {
      if (ln.trim().isEmpty()) continue;
      Address ea = toAddr(Long.parseLong(ln.trim(),16));
      clearListing(ea, ea.add(0));
      disassemble(ea);
    }
    analyzeAll(currentProgram);
    if (base == 0x4000) for (String ln : java.nio.file.Files.readAllLines(java.nio.file.Paths.get("D:/MSX/__work/_spacetaxi/disasm/ghidra_scripts/funcs.txt"))) {
      String[] p = ln.trim().split(" ");
      if (p.length < 2) continue;
      Address fa = toAddr(Long.parseLong(p[0],16));
      try {
        Function f = currentProgram.getListing().getFunctionAt(fa);
        if (f == null) f = createFunction(fa, p[1]);
        if (f != null) f.setName(p[1], SourceType.USER_DEFINED);
        else currentProgram.getSymbolTable().createLabel(fa, p[1], SourceType.USER_DEFINED);
      } catch (Exception e) { println("skipf " + ln + " " + e); }
    }
    try (PrintWriter w = new PrintWriter(new FileWriter(out))) {
      Listing l = currentProgram.getListing();
      for (CodeUnit cu : l.getCodeUnits(new AddressSet(min, mem.getBlock(min).getEnd()), true)) {
        Address ad = cu.getAddress();
        Function f = l.getFunctionAt(ad);
        if (f != null) w.println("\n; ---- " + f.getName() + " ----");
        Symbol[] ss = null;
        String lab = currentProgram.getSymbolTable().getPrimarySymbol(ad) != null ? currentProgram.getSymbolTable().getPrimarySymbol(ad).getName() : "";
        if (cu instanceof Instruction) {
          w.printf("%04X  %-12s %s %s%n", ad.getOffset(), bytes(cu), rename(cu.toString()), lab.isEmpty()?"":"; "+lab);
        } else {
          w.printf("%04X  %-12s %s%n", ad.getOffset(), bytes(cu), cu.toString());
        }
      }
    }
  }
  String rename(String t) {
    java.util.regex.Matcher m = java.util.regex.Pattern.compile("(?<![#0-9a-fx])0x([0-9a-f]{4})").matcher(t);
    StringBuffer sb = new StringBuffer();
    while (m.find()) {
      Symbol sy = currentProgram.getSymbolTable().getPrimarySymbol(toAddr(Long.parseLong(m.group(1),16)));
      m.appendReplacement(sb, (sy != null && sy.getSource() == SourceType.USER_DEFINED) ? sy.getName() : m.group());
    }
    m.appendTail(sb);
    java.util.regex.Matcher m2 = java.util.regex.Pattern.compile("[(]0x([0-9a-f]{2})[)]").matcher(sb.toString());
    StringBuffer sb2 = new StringBuffer();
    while (m2.find()) {
      Symbol sy = currentProgram.getSymbolTable().getPrimarySymbol(toAddr(Long.parseLong(m2.group(1),16)));
      m2.appendReplacement(sb2, "(" + ((sy != null && sy.getSource() == SourceType.USER_DEFINED) ? sy.getName() : "0x"+m2.group(1)) + ")");
    }
    m2.appendTail(sb2);
    return sb2.toString();
  }
  String bytes(CodeUnit cu) throws Exception {
    StringBuilder s = new StringBuilder();
    byte[] b = cu.getBytes();
    for (int i = 0; i < Math.min(b.length, 3); i++) s.append(String.format("%02X ", b[i]));
    return s.toString().trim();
  }
}

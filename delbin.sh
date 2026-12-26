#!/usr/bin/env bash

# ==============================================================================
# delbin.sh - Lefordított binárisok, build és debug könyvtárak törlése
# ==============================================================================

set -euo pipefail

# Lépjünk a szkript könyvtárába (projekt gyökér)
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

echo -e "\033[1;36m[delbin.sh]\033[0m Lefordított binárisok és build könyvtárak tisztítása..."

# 1. Python cache fájlok (__pycache__, *.pyc)
find . -type d -name "__pycache__" -exec rm -rf {} + 2>/dev/null || true
find . -type f -name "*.pyc" -delete 2>/dev/null || true

# 2. TypeScript (dist kimeneti könyvtár)
rm -rf typescript/dist 2>/dev/null || true

# 3. Dart (lefordított binárisok)
rm -f dart/blackjack dart/gui dart/*.exe 2>/dev/null || true

# 4. Go (lefordított binárisok)
rm -f go/blackjack go/blackjack-gui go/main go/gui go/*.exe 2>/dev/null || true

# 5. Pascal (Free Pascal / Lazarus binárisok és tárgykódok)
rm -f pascal/blackjack pascal/blackjack-gui pascal/*.o pascal/*.ppu pascal/lazarus/*.o pascal/lazarus/*.ppu pascal/lazarus/BlackjackLazarus 2>/dev/null || true
rm -rf pascal/lazarus/lib 2>/dev/null || true

# 6. Kotlin (.jar és .class fájlok)
rm -f kotlin/*.jar kotlin/*.class 2>/dev/null || true

# 7. Swift (lefordított binárisok)
rm -f swift/blackjack swift/blackjack-gui 2>/dev/null || true

# 8. C# (build könyvtárak és binárisok)
rm -rf csharp/bin csharp/obj 2>/dev/null || true

# 9. Java (.class fájlok és .jar-ok)
rm -f java/*.class java/**/*.class java/*.jar java/**/*.jar 2>/dev/null || true

# 10. Scala (lefordított .class fájlok vagy cache)
rm -f scala/*.class 2>/dev/null || true

# 11. C és C++ binárisok és tárgykódok
rm -f c/blackjack c/blackjack-gui c/*.o 2>/dev/null || true
rm -f cpp/blackjack cpp/blackjack-gui cpp/*.o 2>/dev/null || true

# 12. Zig (binárisok és gyorsítótárak)
rm -f zig/main zig/gui zig/*.o zig/*.exe 2>/dev/null || true
rm -rf zig/zig-cache zig/zig-out 2>/dev/null || true

# 13. Rust (target könyvtár)
rm -rf rust/target 2>/dev/null || true

# 14. Haskell (bináris, .o és .hi fájlok)
rm -f haskell/blackjack haskell/blackjack-gui haskell/*.o haskell/*.hi 2>/dev/null || true

# 15. Általános biztonsági takarítás (ha bárhol keletkezett .class, .o, .hi, .jar, .ppu)
find . -maxdepth 3 -type f \( -name "*.class" -o -name "*.hi" -o -name "*.ppu" \) -delete 2>/dev/null || true

echo -e "\033[1;32m[delbin.sh]\033[0m A tisztítás sikeresen befejeződött! Minden bináris és build fájl eltávolítva."

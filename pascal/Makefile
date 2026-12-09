# Makefile - Pascal (Free Pascal / Lazarus) Blackjack
FPC = fpc
FPC_FLAGS = -O2

.PHONY: all cli gui clean

all: cli gui

cli:
	$(FPC) $(FPC_FLAGS) main.pas -oblackjack

gui:
	$(FPC) $(FPC_FLAGS) gui.pas -oblackjack-gui

clean:
	rm -f blackjack blackjack-gui *.o *.ppu lazarus/*.o lazarus/*.ppu lazarus/lib/*/* 2>/dev/null || true

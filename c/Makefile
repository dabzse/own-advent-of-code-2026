CC = gcc
CFLAGS = -std=c11 -O2 -Wall -Wextra
TARGET = blackjack

GTK_CFLAGS = $(shell pkg-config --cflags gtk+-3.0)
GTK_LIBS = $(shell pkg-config --libs gtk+-3.0)

all: $(TARGET)

$(TARGET): main.c
	$(CC) $(CFLAGS) -o $(TARGET) main.c

gui: gui.c
	$(CC) $(CFLAGS) $(GTK_CFLAGS) -o blackjack-gui gui.c $(GTK_LIBS)

clean:
	rm -f $(TARGET) blackjack-gui *.o

.PHONY: all gui clean

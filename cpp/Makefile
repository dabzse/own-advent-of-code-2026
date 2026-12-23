CXX = g++
CXXFLAGS = -std=c++20 -O2 -Wall -Wextra
TARGET = blackjack
GUI_TARGET = blackjack-gui

GTK_CFLAGS = $(shell pkg-config --cflags gtk+-3.0)
GTK_LIBS = $(shell pkg-config --libs gtk+-3.0)

all: $(TARGET)

$(TARGET): main.cpp
	$(CXX) $(CXXFLAGS) -o $(TARGET) main.cpp

gui: $(GUI_TARGET)

$(GUI_TARGET): gui.cpp
	$(CXX) $(CXXFLAGS) $(GTK_CFLAGS) -o $(GUI_TARGET) gui.cpp $(GTK_LIBS)

clean:
	rm -f $(TARGET) $(GUI_TARGET)

.PHONY: all gui clean

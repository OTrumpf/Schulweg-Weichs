# PC-Tests der Firmware-Logik. ArduinoJson (v7) muss erreichbar sein:
#   make ARDUINOJSON=/pfad/zu/ArduinoJson/src
ARDUINOJSON ?= ../.pio/libdeps/nodemcuv2/ArduinoJson/src
SRC = ../schulweg-logger
build/test_logic: test_logic.cpp $(SRC)/timeutil.cpp $(SRC)/schoolcal.cpp $(SRC)/tracker.cpp $(SRC)/mvg.cpp
	mkdir -p build
	g++ -std=c++17 -Wall -Wextra -O1 -I$(ARDUINOJSON) -o $@ $^
	./$@
.PHONY: clean
clean:
	rm -rf build

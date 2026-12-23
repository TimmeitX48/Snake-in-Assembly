ifeq ($(OS),Windows_NT)
TARGET = snakee.exe
OBJS   = snakee.o

$(TARGET): $(OBJS)
	gcc -o $(TARGET) $(OBJS)

$(OBJS): snakee.asm
	nasm -f win64 -o $(OBJS) snakee.asm
else
snakee: snakee.o
	ld -L/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/usr/lib -L/usr/local/lib -lSystem -o snakee snakee.o

snakee.o: snakee.asm
	nasm -fmacho64 -o snakee.o snakee.asm
endif

clean:
ifdef OBJS
	del $(OBJS)
else
	rm -f snakee snakee.o
endif

.PHONY: clean

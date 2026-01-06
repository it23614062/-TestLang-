# Makefile for testlang DSL compiler (Windows-compatible)
CC = gcc
LEX = flex
YACC = bison
CFLAGS = -Wall -g -Wno-unused-function
OBJS = lex.yy.o parser.tab.o 
TARGET = testlang

# Default build target
all: $(TARGET)

# Build parser and lexer
parser.tab.c parser.tab.h: parser.y
	$(YACC) -d parser.y

lex.yy.c: lexer.l parser.tab.h
	$(LEX) lexer.l

# Compile object files
lex.yy.o: lex.yy.c
	$(CC) $(CFLAGS) -c lex.yy.c -o lex.yy.o

parser.tab.o: parser.tab.c
	$(CC) $(CFLAGS) -c parser.tab.c -o parser.tab.o

# Link everything into the executable
# On Windows, we do NOT use -lfl (that library doesn’t exist)
$(TARGET): $(OBJS)
	$(CC) $(CFLAGS) -o $(TARGET) $(OBJS)

# Clean up all generated files 
clean:
	rm -f $(TARGET) lex.yy.c parser.tab.c parser.tab.h *.o GeneratedTests.java

test: $(TARGET)
	./$(TARGET) example.test


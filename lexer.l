%{
#include "parser.tab.h"
#include <string.h>
#include <stdlib.h>

extern int yylineno;
%}
%option yylineno

%%

"config"            { return CONFIG; }
"base_url"          { return BASE_URL; }
"header"            { return HEADER; }
"let"               { return LET; }
"test"              { return TEST; }
"GET"               { return GET; }
"POST"              { return POST; }
"PUT"               { return PUT; }
"DELETE"            { return DELETE; }
"expect"            { return EXPECT; }
"status"            { return STATUS; }
"body"              { return BODY; }
"contains"          { return CONTAINS; }

\"([^\"\\]|\\.)*\"   { yylval.string_value = strdup(yytext); return STRING; }
[0-9]+              { yylval.number_value = atoi(yytext); return NUMBER; }
[A-Za-z_][A-Za-z0-9_]* { yylval.string_value = strdup(yytext); return IDENTIFIER; }

[0-9]+[A-Za-z_][A-Za-z0-9_]* { yylval.number_value = atoi(yytext); return NUMBER; } // This will be treated as a NUMBER token, allowing the parser to catch the error

"="                 { return EQUALS; }
"{"                 { return LEFT_BRACE; }
"}"                 { return RIGHT_BRACE; }
";"                 { return SEMICOLON; }

[ \t\r\n]+          { /* skip whitespace */ }
"//".*              { /* skip single-line comment */ }

.                   { 
    fprintf(stderr, "Line %d: Unknown token: %s\n", yylineno, yytext); 
    exit(1); 
}

%%

int yywrap() { return 1; }
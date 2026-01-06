%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>

// Parser declarations
int yylex(void);
extern FILE* yyin;
extern int yylineno;
void yyerror(const char *s);

// Error tracking
static int error_occurred = 0;

// Constants
#define MAX_VARS 128
#define MAX_HEADERS 128
#define MAX_REQUEST_HEADERS 10
#define TEMP_FILENAME "__tests_buffer.tmp"

// Data structures
typedef struct {
    char name[128];
    char V[1024];
} Variable;

typedef struct {
    char* K;
    char* V;
} Header;

typedef struct {
    char* K;
    char* V;
} RequestHeader;

// Global state for current request
static Variable variables[MAX_VARS];
static int variable_count = 0;

static Header headers[MAX_HEADERS];
static int header_count = 0;
static char* base_url = NULL;
static FILE* java_tests_buffer = NULL;

// Current request state
static char* current_request_body = NULL;
static RequestHeader request_headers[MAX_REQUEST_HEADERS];
static int request_header_count = 0;

// HELPER FUNCTIONS 

// Create a copy of a string
char* copy_string(const char* source) {
    if (!source) return NULL;
    char* result = malloc(strlen(source) + 1);
    strcpy(result, source);
    return result;
}

// Remove quotes from strings: "hello" -> hello
char* remove_quotes(const char* text) {
    if (!text) return copy_string("");
    
    size_t length = strlen(text);
    if (length >= 2 && text[0] == '"' && text[length - 1] == '"') {
        char* result = malloc(length - 1);
        memcpy(result, text + 1, length - 2);
        result[length - 2] = '\0';
        return result;
    }
    return copy_string(text);
}

// Replace $variables with their values in a string
char* replace_variables(const char* input) {
    if (!input) return copy_string("");
    
    char* result = copy_string(input);
    
    for (int i = 0; i < variable_count; i++) {
        char variable_ref[256];
        snprintf(variable_ref, sizeof(variable_ref), "$%s", variables[i].name);
        char* variable_value = variables[i].V;
        
        char* found_pos;
        while ((found_pos = strstr(result, variable_ref))) {
            size_t start_pos = found_pos - result;
            size_t ref_length = strlen(variable_ref);
            size_t value_length = strlen(variable_value);
            size_t new_length = strlen(result) - ref_length + value_length;
            
            char* new_buffer = malloc(new_length + 1);
            memcpy(new_buffer, result, start_pos);
            memcpy(new_buffer + start_pos, variable_value, value_length);
            strcpy(new_buffer + start_pos + value_length, found_pos + ref_length);
            
            free(result);
            result = new_buffer;
        }
    }
    return result;
}

// CODE GENERATION 

void initialize_code_generation() {
    java_tests_buffer = fopen(TEMP_FILENAME, "w+");
    if (!java_tests_buffer) {
        perror("Failed to create temporary file");
        exit(1);
    }
}

void finalize_code_generation() {
    if (error_occurred) {
        fclose(java_tests_buffer);
        remove(TEMP_FILENAME);
        exit(1);
    }
    
    // Create the final Java test file
    FILE* java_file = fopen("GeneratedTests.java", "w");
    if (!java_file) {
        perror("Failed to create GeneratedTests.java");
        exit(1);
    }

    // Write Java file header
    fprintf(java_file,
        "import org.junit.jupiter.api.*;\n"
        "import static org.junit.jupiter.api.Assertions.*;\n"
        "import java.net.http.*; import java.net.*; import java.time.Duration;\n"
        "import java.nio.charset.StandardCharsets; import java.util.*;\n\n"
        "public class GeneratedTests {\n"
        "  static String BASE = \"%s\";\n"
        "  static Map<String,String> DEFAULT_HEADERS = new HashMap<>();\n"
        "  static HttpClient client;\n\n"
        "  @BeforeAll\n"
        "  static void setup() {\n"
        "    client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();\n",
        remove_quotes(base_url ? base_url : "\"http://localhost:8080\"")
    );

    // Add default headers to setup method
    for (int i = 0; i < header_count; i++) {
        char* K = remove_quotes(headers[i].K);
        char* V = remove_quotes(headers[i].V);
        fprintf(java_file, "    DEFAULT_HEADERS.put(\"%s\",\"%s\");\n", K, V);
        free(K);
        free(V);
    }
    fprintf(java_file, "  }\n");

    // Copy generated test methods from buffer
    rewind(java_tests_buffer);
    int ch;
    while ((ch = fgetc(java_tests_buffer)) != EOF) {
        fputc(ch, java_file);
    }
    
    // Close Java class
    fprintf(java_file, "}\n");
    
    // Cleanup
    fclose(java_file);
    fclose(java_tests_buffer);
    remove(TEMP_FILENAME);
}

// CONFIGURATION 

void set_base_url(const char* url) {
    free(base_url);
    base_url = copy_string(url);
}

void add_header(const char* K, const char* V) {
    headers[header_count].K = copy_string(K);
    headers[header_count].V = copy_string(V);
    header_count++;
}

void define_variable(const char* name, const char* V) {
    strncpy(variables[variable_count].name, name, 127);
    char* unquoted_value = remove_quotes(V);
    strncpy(variables[variable_count].V, unquoted_value, 1023);
    free(unquoted_value);
    variable_count++;
}

// TEST GENERATION 

void start_test_method(const char* test_name) {
    fprintf(java_tests_buffer, "\n@Test\n  void test_%s() throws Exception {\n", test_name);
}

void end_test_method() {
    fprintf(java_tests_buffer, "  }\n");
}

void generate_http_request_start(const char* method, const char* path) {
    // Process path with variable substitution
    char* processed_path = replace_variables(path);
    char* clean_path = remove_quotes(processed_path);

    // Generate request builder start
    fprintf(java_tests_buffer, 
        "    HttpRequest.Builder b = HttpRequest.newBuilder(URI.create(BASE + \"%s\"))\n"
        "      .timeout(Duration.ofSeconds(10))\n", 
        clean_path);

    free(processed_path);
    free(clean_path);
}

void generate_http_request_method(const char* method, const char* body) {
    // Add method and body for POST/PUT
    if (strcmp(method, "POST") == 0 || strcmp(method, "PUT") == 0) {
        char* processed_body = body ? replace_variables(body) : copy_string("");
        fprintf(java_tests_buffer, "      .%s(HttpRequest.BodyPublishers.ofString(%s));\n", method, processed_body);
        free(processed_body);
    } else {
        fprintf(java_tests_buffer, "      .%s();\n", method);
    }
}

void generate_custom_headers() {
    // Generate all custom headers stored during request parsing
    for (int i = 0; i < request_header_count; i++) {
        char* clean_name = remove_quotes(request_headers[i].K);
        char* processed_value = replace_variables(request_headers[i].V);
        fprintf(java_tests_buffer, "    b.header(\"%s\", %s);\n", clean_name, processed_value);
        free(clean_name);
        free(processed_value);
        free(request_headers[i].K);
        free(request_headers[i].V);
    }
    // Reset for next request
    request_header_count = 0;
}

void generate_default_headers() {
    // Add default headers
    fprintf(java_tests_buffer,
        "    for (var e: DEFAULT_HEADERS.entrySet()) b.header(e.getKey(), e.getValue());\n");
}

void generate_http_request_send() {
    // Send request and get response
    fprintf(java_tests_buffer,
        "    HttpResponse<String> resp = client.send(b.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));\n\n");
}

void add_request_header(const char* header_name, const char* header_value) {
    // Store the header to be generated later, after the HTTP method
    if (request_header_count < MAX_REQUEST_HEADERS) {
        request_headers[request_header_count].K = copy_string(header_name);
        request_headers[request_header_count].V = copy_string(header_value);
        request_header_count++;
    }
}

void set_request_body(const char* body) {
    free(current_request_body);
    current_request_body = copy_string(body);
}

void generate_status_assertion(int expected_code) {
    fprintf(java_tests_buffer, "    assertEquals(%d, resp.statusCode());\n", expected_code);
}

void generate_body_assertion(const char* expected_content) {
    char* processed_content = replace_variables(expected_content);
    fprintf(java_tests_buffer, "    assertTrue(resp.body().contains(%s));\n", processed_content);
    free(processed_content);
}

void generate_header_contains_assertion(const char* header_name, const char* expected_value) {
    char* clean_header_name = remove_quotes(header_name);
    char* processed_value = replace_variables(expected_value);
    fprintf(java_tests_buffer, 
        "    assertTrue(resp.headers().firstValue(\"%s\").orElse(\"\").contains(%s));\n", 
        clean_header_name, processed_value);
    free(clean_header_name);
    free(processed_value);
}

void generate_header_equals_assertion(const char* header_name, const char* expected_value) {
    char* clean_header_name = remove_quotes(header_name);
    char* processed_value = replace_variables(expected_value);
    fprintf(java_tests_buffer, 
        "    assertEquals(%s, resp.headers().firstValue(\"%s\").orElse(\"\"));\n", 
        processed_value, clean_header_name);
    free(clean_header_name);
    free(processed_value);
}
%}

// PARSER GRAMMAR 

%union {
    char* string_value;
    int number_value;
}

%token <string_value> STRING IDENTIFIER
%token <number_value> NUMBER

%token CONFIG BASE_URL HEADER LET TEST 
%token GET POST PUT DELETE EXPECT STATUS BODY CONTAINS
%token EQUALS LEFT_BRACE RIGHT_BRACE SEMICOLON

%type <string_value> variable_value

%%

program: 
    declarations test_cases;

declarations: 
    /* empty */ 
    | declarations declaration;

declaration:
    CONFIG LEFT_BRACE config_items RIGHT_BRACE
    | LET IDENTIFIER EQUALS variable_value SEMICOLON { 
        define_variable($2, $4); 
        free($2); 
        free($4); 
      }
    | LET NUMBER EQUALS variable_value SEMICOLON {
        fprintf(stderr, "Line %d: expected IDENT after 'let'\n", yylineno);
        error_occurred = 1;
        YYABORT;
      };

config_items: 
    /* empty */ 
    | config_items config_item;

config_item:
    BASE_URL EQUALS STRING SEMICOLON { 
        set_base_url($3); 
        free($3); 
      }
    | HEADER STRING EQUALS STRING SEMICOLON { 
        add_header($2, $4); 
        free($2); 
        free($4); 
      };

variable_value:
    STRING { $$ = $1; }
    | NUMBER { 
        char buffer[64]; 
        sprintf(buffer, "\"%d\"", $1); 
        $$ = strdup(buffer); 
      };

test_cases: 
    /* empty */ 
    | test_cases test_case;

test_case:
    TEST IDENTIFIER LEFT_BRACE { 
        start_test_method($2); 
        free($2); 
      } test_steps RIGHT_BRACE { 
        end_test_method(); 
      };

test_steps: 
    /* empty */ 
    | test_steps test_step ;

test_step:
    // GET and DELETE requests (no body) - with semicolon
    GET STRING SEMICOLON { 
        generate_http_request_start("GET", $2);
        generate_http_request_method("GET", NULL);
        generate_default_headers();
        generate_http_request_send();
        free($2); 
      }
    | DELETE STRING SEMICOLON { 
        generate_http_request_start("DELETE", $2);
        generate_http_request_method("DELETE", NULL);
        generate_default_headers();
        generate_http_request_send();
        free($2); 
      }
    // POST/PUT requests with body and optional headers - with semicolon
    | POST STRING LEFT_BRACE request_items RIGHT_BRACE SEMICOLON { 
        generate_http_request_start("POST", $2);
        generate_http_request_method("POST", current_request_body);
        generate_custom_headers();  // Custom headers added AFTER method
        generate_default_headers();
        generate_http_request_send();
        free($2); 
        free(current_request_body);
        current_request_body = NULL;
      }
    | PUT STRING LEFT_BRACE request_items RIGHT_BRACE SEMICOLON { 
        generate_http_request_start("PUT", $2);
        generate_http_request_method("PUT", current_request_body);
        generate_custom_headers();  // Custom headers added AFTER method
        generate_default_headers();
        generate_http_request_send();
        free($2); 
        free(current_request_body);
        current_request_body = NULL;
      }
    // GET without semicolon (missing semicolon case)
    | GET STRING {
        fprintf(stderr, "Line %d: expected ';' after request\n", yylineno);
        error_occurred = 1;
        YYABORT;
      }
    // DELETE without semicolon (missing semicolon case)
    | DELETE STRING {
        fprintf(stderr, "Line %d: expected ';' after request\n", yylineno);
        error_occurred = 1;
        YYABORT;
      }
    // POST without semicolon (missing semicolon case)
    | POST STRING LEFT_BRACE request_items RIGHT_BRACE {
        fprintf(stderr, "Line %d: expected ';' after request\n", yylineno);
        error_occurred = 1;
        YYABORT;
      }
    // PUT without semicolon (missing semicolon case)
    | PUT STRING LEFT_BRACE request_items RIGHT_BRACE {
        fprintf(stderr, "Line %d: expected ';' after request\n", yylineno);
        error_occurred = 1;
        YYABORT;
      }
    // Assertions
    | EXPECT STATUS EQUALS NUMBER SEMICOLON { 
        generate_status_assertion($4); 
      }
    | EXPECT BODY CONTAINS STRING SEMICOLON { 
        generate_body_assertion($4); 
        free($4); 
      }
    | EXPECT HEADER STRING CONTAINS STRING SEMICOLON { 
        generate_header_contains_assertion($3, $5); 
        free($3); 
        free($5); 
      }
    | EXPECT HEADER STRING EQUALS STRING SEMICOLON { 
        generate_header_equals_assertion($3, $5); 
        free($3); 
        free($5); 
      }
    // Error cases for assertions
    | EXPECT STATUS EQUALS STRING SEMICOLON {
        fprintf(stderr, "Line %d: expected NUMBER for status\n", yylineno);
        error_occurred = 1;
        YYABORT;
      };

request_items:
    /* empty */
    | request_items request_item;

request_item:
    HEADER STRING EQUALS STRING SEMICOLON {
        add_request_header($2, $4);
        free($2);
        free($4);
    }
    | BODY EQUALS STRING SEMICOLON {
        set_request_body($3);
        free($3);
    }
    | BODY EQUALS NUMBER SEMICOLON {
        fprintf(stderr, "Line %d: expected STRING after 'body ='\n", yylineno);
        error_occurred = 1;
        YYABORT;
    };

%%

int main(int argc, char** argv) {
    // Open input file if provided
    if (argc > 1) {
        yyin = fopen(argv[1], "r");
        if (!yyin) {
            perror(argv[1]);
            return 1;
        }
    }
    
    // Generate Java tests
    initialize_code_generation();
    yyparse();
    finalize_code_generation();
    
    if (!error_occurred) {
        printf("GeneratedTests.java created successfully.\n");
    }
    return error_occurred;
}

void yyerror(const char* error_message) {
    if (!error_occurred) {
        // For all other syntax errors, provide generic message
        fprintf(stderr, "Line %d: syntax error\n", yylineno);
        error_occurred = 1;
    }
}

TestLang++ API Testing DSL  
SE2062 - Programming Languages 
IT23614062


1. Introduction 
 
This report outlines the design, development and successful implementation of TestLang++, a Domain Specific Language (DSL) designed for testing backend HTTP APIs.  The main goal was to implement an entire compiler system using Flex for the lexical analysis and Bison for the syntax analysis, compiling a human-readable high-level .test file into a GeneratedTests.java file. GeneratedTests.java is a normal JUnit 5 test class that uses Java's native HttpClient to run the API tests outlined in the test file against a backend service. It was important that the entire system was developed in VS code and tested on a modern Java 21 Spring Boot backend in order to guarantee support in the latest long-term support release of Java. 
 
 
 
2. Project Overview 
 
TestLang++ is a declarative language that is designed to be simple and expressive while defining API test suites. The specification for the language is based on a few key constructs that support a clear and maintainable style of writing tests. 

• config Block: An optional block at the top of the file where users can define a global base_url and default header values to apply to all subsequent requests. This reduces the user's need to be repetitive in their test definitions. 
 
• let Statements: Lets allow for declaring global string or integer values for variables declared. These variables can be substituted in request paths and the body of requests using a “$variable” 
substitution syntax, making tests more dynamic and easier to manage. 
 
 
• test Blocks: A test block defines a single test case that is considered independent of other test cases. A test block adheres directly to a “@Test” annotated method to be in the generated JUnit 5 class. Within a test block, a user can define a series of HTTP requests (GET, POST, PUT, DELETE) followed by assertions to verify the API's responses. 
 
 
 
3. Implementation specifics 
 
Flex and Bison, two widely used open-source computer programs (compilers), are used to implement the compiler itself and provide the processing of the TestLang++ source code into a final Java test file. 
 
• Lexical Analysis (lexer.l) 

The lexer is responsible for reading and tokenizing the input in the .test file. As with most lexers, it uses regular expressions to match the keywords (test, expect, status) and literals (strings and numbers), along with identifiers (used for variable and test names) and symbols (= ;  {  }). The lexer ignores whitespace ( [ \t\r\n]+ )and comments ("//".* ) to simplify the input for the parser further. 
 
• Syntax Analysis (parser.y)

The parser takes the token stream generated from the lexer and checks that stream against the formal grammar of the language given in production rules. As the parser finds a successfully defined grammatical structure (for example, let statements or POST requests), it will execute a C action associated with that successfully defined grammatical structure. These actions are the heart of the code generator; they dynamically build the Java code by describing to a temporary file, substituting variable values, and converting DSL constructs into Java HttpClient and JUnit 5 syntax. Spring Boot is the back end of the project, and it is written in Java 21, so the code generator produces test code that is ready to run within the ecosystem. 
 
 
4. Compilation and Usage 
The entire build process for the TestLang++ compiler is automated and managed by a Makefile. This is important because it ensures a consistent, reliable, and efficient compilation process. Instead of manually running multiple commands to compile the lexer and parser, a developer can simply use the make utility. The Makefile handles all the necessary steps and dependencies, only rebuilding components that have changed, which saves significant time during development. The following steps outline the complete workflow for compiling the parser, generating the tests, and executing them. 

•	Compile the DSL Parser: From the project's root directory, execute the “make” command. This uses the provided Makefile to compile the lexer.l and parser.y files into a native executable named testlang. When executing the “make clean” command, it provides a standard way to remove all generated files.
![Compile the DSL Parser: From the project's root directory, execute the “make” command.This uses the provided Makefile to compile the lexer.l and parser.y files into a native executable named testlang. When executing the “make clean” command, it provides a standard way to remove all generated files.](pp_images/Compile_the_DSL_Parser.png)
 

•	Generate the Java Test File: Run the compiled parser, passing the source .test file as an argument. This command generates the GeneratedTests.java file in the same directory and displays the message “GeneratedTests.java created successfully.”
![Generate the Java Test File: Run the compiled parser, passing the source .test file as an argument. This command generates the GeneratedTests.java file in the same directory and displays the message “GeneratedTests.java created successfully.” ](pp_images/Generate_the_Java_Test_File.png)
 

•	Execute JUnit Tests: Open the project (it23614062_backend) in IntelliJ IDEA. The IDE will automatically recognize the project structure. Ensure the GeneratedTests.java file is in the correct test package(src/test/java/com/example/it23614062_backend). Start the backend: Before running any tests, you must first run the main application. Find the It23614062BackendApplication file and run it.Execute the test suite: Once the application is running, find the GeneratedTests file, right-click on it, and select Run 'GeneratedTests'. This is the project structure 
![Execute JUnit Tests:Open the project (it23614062_backend) in IntelliJ IDEA. The IDE will automatically recognize the project structure. Ensure the GeneratedTests.java file is in the correct test package(src/test/java/com/example/it23614062_backend). Start the backend: Before running any tests, you must first run the main application. Find the It23614062BackendApplication file and run it.Execute the test suite: Once the application is running, find the GeneratedTests file, right-click on it, and select Run 'GeneratedTests'.](pp_images/Execute_JUnit_Tests.png)


5. Error Handling 
A feature of the parser is its ability to provide clear and precise error messages for syntactically incorrect code. This helps the user quickly identify and fix issues in their test files. 
 
• Invalid Identifier: Identifiers must not start with a digit. 
o Invalid Code Part: 
  ![Invalid Identifier: Invalid Code Part:](pp_images/Invalid_Identifier_Invalid_Code_Part.png)
 
o Output: 
  ![Invalid Identifier:  Output: ](pp_images/Invalid_Identifier-Output.png)
 
• Type Mismatch for Request Body: A request body must be a STRING literal. 
o Invalid Code Part: 
  ![Type Mismatch for Request Body:Invalid Code Part:](pp_images/Type_Mismatch_for_Request_Body_Invalid_Code_Part.png)

o Output: 
  ![Type Mismatch for Request Body: Output: ](pp_images/Type_Mismatch_for_Request_Body_Output.png)
 
• Type Mismatch for Status Assertion: An expect status check must compare against a 
NUMBER. 
o Invalid Code Part: 
  ![Type Mismatch for Status Assertion: Invalid Code Part:](pp_images/Type_Mismatch_for_Status_Assertion_Invalid_Code_Part.png)

o Output: 
  ![Type Mismatch for Status Assertion: Output: ](pp_images/Type_Mismatch_for_Status_ssertion_Output.png)
 
• Missing Semicolon After Request: Every request statement must be terminated by a 
semicolon. 
o Invalid Code Part: 
  ![Missing Semicolon After Request: Invalid Code Part:](pp_images/Missing_Semicolon_After_Request_Invalid_Code_Part.png)
 
o Output: 
 ![Missing Semicolon After Request: Output: ](pp_images/Missing_Semicolon_After_Request_Output.png)
 
6. Generated Java Code 
![Generated Java Code part1 ](pp_images/Generated_Java_Code-1.png)
![Generated Java Code part2](pp_images/Generated_Java_Code-2.png)

 
7. Testing Results 
 
The generated GeneratedTests.java file was executed within IntelliJ IDEA against the running Java 21 Spring Boot backend. The test suite, containing four distinct test cases (Login, GetUser, UpdateUser, and DeleteUser), completed successfully.  
 
 ![Testing Results](pp_images/Testing_Results.png)
 
 
 
 
8. Conclusion 
 
In conclusion, this project successfully produces a full-fledged and functioning compiler for the TestLang++ DSL. The implementation with Flex and Bison correctly parses the specified language constructs and synthesizes delineated, runnable JUnit 5 test code. The implemented system even handled configuration, variables, all HTTP methods required, and multiple assertions. In addition, error reporting has been made clear, as demonstrated in the tests for the project. Successful end to-end execution alongside a contemporary Java 21 back-end guarantees the correctness of the execution process for the entire project and satisfactorily meets the stated objectives of the assignment specification.
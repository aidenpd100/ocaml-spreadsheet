/* getting AST variants */
%{
  open Ast
%}

(* tokens *)
%token <float> NUMBER
%token <Coord.t> REF
%token <string> FUNCTION_NAME
%token PLUS MINUS STAR SLASH
%token LPAREN RPAREN COMMA COLON
%token EOF

/* Precedents in ascedning order (going down) & directional associations 
   %left - group left first when multiple operators of same precedence sequentially
   UMINUS - not a real token, just names the highest level for unary minus */
%left PLUS MINUS
%left STAR SLASH
%nonassoc UMINUS

/* the parser's entry point is the rule main, and it produces an Ast.expr */
%start <Ast.expr> main

%%

main:
  /* ensures the parser consumes the entire formula */
  | e = expr; EOF                 { e }

expr:
  | n = NUMBER                    { Num n }
  | c = REF                       { Ref c }
  | LPAREN; e = expr; RPAREN      { e }
  /* %prec UMINUS - use UMINUS's precedence, not MINUS's, so -A1+1 = (-A1)+1 */
  | MINUS; e = expr %prec UMINUS  { Neg e }
  | l = expr; PLUS;  r = expr     { Binop (Add, l, r) }
  | l = expr; MINUS; r = expr     { Binop (Sub, l, r) }
  | l = expr; STAR;  r = expr     { Binop (Mul, l, r) }
  | l = expr; SLASH; r = expr     { Binop (Div, l, r) }
  /* separated_list(COMMA, arg) creates an ocaml arg list called args here */
  | f = FUNCTION_NAME; LPAREN; args = separated_list(COMMA, arg); RPAREN
                                  { Call (String.uppercase_ascii f, args) }

/* Ranges are only allowed as an argument to a function, so "=A1:A3" alone is a syntax error. */
arg:
  | a = REF; COLON; b = REF       { Range (a, b) }
  | e = expr                      { Expr e }
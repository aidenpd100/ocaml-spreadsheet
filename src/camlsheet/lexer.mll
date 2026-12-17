(* ocaml code up here
   getting the token types set in the parser 
   declaring a new exception called Error that carries a string message *)
{
  open Parser

  exception Error of string
}

let digit = ['0'-'9']          (* digit chars 0 - 9 *)
let letter = ['A'-'Z' 'a'-'z'] (* upper and lowercase chars *)
(*
acceptable number formats
1        1.        1.1      .1
*)
let exponent = ['e' 'E'] ['+' '-']? digit+
let number = (digit+ ('.' digit*)? | '.' digit+) exponent?

(* This rule turns a formula (without its leading '=') into a stream
   of tokens
   rule is keyword for letting it know the lexer function is coming
   function name is Lexer.token & it takes in a lexbuf
   parse starts the list of cases like match *)

rule token = parse
| [' ' '\t']
    (* valid whitespace: space & tab
       recursive call w/ the cursor moved past the whitespace char 
       b/c we dont have a whitespace token to consume this *)
    { token lexbuf }

| number as n
    (* number *)
    { NUMBER (float_of_string n) }

| (letter+ digit+) as r
    (* cell reference ex: B1 *)
    { match Coord.of_a1 r with
      | Some c -> REF c
      | None ->
        (* building string w/ where the current ref match began and the whole ref it tried to match w/ *)
        raise (Error (Printf.sprintf "At offset %d: invalid cell reference %s"
                        (Lexing.lexeme_start lexbuf) r)) }
| letter+ as function_name
    (* only consecutive letter(s)
       will be tested for being function names
       after we determined its not part of a cell ref 
       
       decided not to test for function name validity here b/c
       in the evaluator we can give #NAME? error
       which is more helpful than #PARSE!*)
    { FUNCTION_NAME function_name }
| '+'
    { PLUS }
| '-'
    { MINUS }
| '*'
    { STAR }
| '/'
    { SLASH }
| '('
    { LPAREN }
| ')'
    { RPAREN }
| ','
    { COMMA }
| ':'
    { COLON }
| eof
    (* end of file is the normal way a formula ends *)
    { EOF }
| _
    { raise (Error (Printf.sprintf "At offset %d: unexpected character"
                      (Lexing.lexeme_start lexbuf))) }
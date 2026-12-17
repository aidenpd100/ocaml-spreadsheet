open Core

let parse (formula : string) : (Ast.expr, string) result =
  (* lex buffer - sequence of raw characters w/ a cursor starting from the front *)
  let lexbuf = Lexing.from_string formula in
  (* parsing formula w/ rules from lexer - parser goes 1 token at a time using the lexer *)
  match Parser.main Lexer.token lexbuf with
  | e -> Ok e                               (* able to parse the formula into tokens & grammar followed *)
  | exception Lexer.Error msg -> Error msg  (* characters don't form a valid token *)
  | exception Parser.Error ->               (* valid tokens but grammar rules violated *)
    (* Lexing.lexeme_start lexbuf holds the position
       of the last token the elxer gave the parser
       so its the one that broke the grammar *)
    Error (sprintf "At offset %d: syntax error" (Lexing.lexeme_start lexbuf))

(* each character must be a digit or '.', '+', '-'
   its a restriction for Float.of_string_opt b/c that accepts stuff like "nan" *)
let looks_like_number (raw_cell_text : string) : bool =
  String.for_all raw_cell_text ~f:(fun c -> Char.is_digit c || String.mem ".+-eE" c)

let parse_cell raw_cell_text : (Ast.expr, string) result =
  (* stripping whitespace in case formulas or numbers have whitespace around the edges
     (in which case would've been treated as string) *)
  let cell_text = String.strip raw_cell_text in
  (* seeing if cell has a formula or is just an expression 
     chop_prefix consumes the prefix *)
  match String.chop_prefix cell_text ~prefix:"=" with
  | Some formula -> parse formula (* '=' -> it's a formula *)
  | None -> (* no '=' -> see if its a number or a string *)
    (* try to create a float out of what looks to be a number *)
    (match if looks_like_number cell_text then Float.of_string_opt cell_text else None with
     | Some n -> Ok (Ast.Num n)             (* number -> create Num AST singleton *)
     | None -> Ok (Ast.Str raw_cell_text))  (* not a number means its a string -> create str AST singleton *)
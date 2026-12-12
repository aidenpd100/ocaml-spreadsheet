(** [parse formula] parses a formula w/o leading '='
     uses ocamllex lexer & menhir parser

     errors from the lexer and parser propagate as error messages
     w/ 0-index positions for the position of the error
     [parse "8*9+10"] = [Ok (Binop (Add, Binop (Mul, Num 8., Num 9.), Num 10.))]
     [parse "1#2"] = [Error "At offset 1: unexpected character"]
*)
val parse : string -> (Ast.expr, string) result

(** [parse_cell raw_cell_text] converts the cell text into AST's
    leading = -> formula
    valid float -> num cell
    anything else -> text cell *)
val parse_cell : string -> (Ast.expr, string) result
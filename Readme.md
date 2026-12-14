## Progress

**Files:** `src/camlsheet/lexer.mll`, `parser.mly`, `ast.ml(i)`, `formula.ml(i)`, `evaluator.ml(i)`, `src/coord.ml(i)`

**Working**
- Lexer (ocamllex) and parser (Menhir): numbers, cell refs, `+ - * /`, unary minus, parentheses, function calls with ranges (`SUM(A1:B3, 5)`)
- Precedence:  unary minus binds tightest, then `*` and `/`, then `+` and `-`
- Errors come back as `Error "At offset N: ..."` (bad cell ref, bad character, syntax error)
- `Formula.parse_cell`: `=...` is a formula, a number is `Num`, anything else is text
- Evaluator: arithmetic, plus `SUM`, `AVG`, `MIN`, `MAX`, `COUNT`
- Errors are values (`#DIV/0!`, `#VALUE!`, `#NAME?`) that pass through formulas that use them
- `Ast.refs`: the cells a formula reads, with ranges expanded and no duplicates (used for the dependency graph)
- `Coord`: `A1` ↔ (row, col), and rectangular ranges

**Design choices**
- `eval` takes `lookup : Coord.t -> value`, so the evaluator doesn't depend on `Sheet` and can be tested with a fake sheet
- Function names are one generic token, so an unknown name is a `#NAME?` result, not a parse error
- Empty cells: 0 in arithmetic, skipped by functions
- Text inside a range is skipped; text passed straight to a function gives `#VALUE!`

**Not done yet**
- Leading zeros are accepted (`A01` reads as `A1`)

**If you wanna test it**
    dune utop src
    Camlsheet.Formula.parse_cell "=SUM(A1:A3, 5)";;

**Tests:** `test/test_interpreter.ml` (Formula & Evaluator)

**AI Usage:**
- My guy Claude has been the most helpful with
    - giving skeletons of code to work with
    - catching my errors after I'm done writing stuff
    - providing test cases to close in on completing the coverage 
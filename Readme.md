## Progress

**Files:** `src/camlsheet/lexer.mll`, `parser.mly`, `ast.ml(i)`, `formula.ml(i)`, `evaluator.ml(i)`, `src/coord.ml(i)`, `state.ml`

**Working**
- Lexer (ocamllex) and parser (Menhir): numbers, cell refs, `+ - * /`, unary minus, parentheses, function calls with ranges (`SUM(A1:B3, 5)`)
- Precedence:  unary minus binds tightest, then `*` and `/`, then `+` and `-`
- Errors come back as `Error "At offset N: ..."` (bad cell ref, bad character, syntax error)
- `Formula.parse_cell`: `=...` is a formula, a number is `Num`, anything else is text
- Evaluator: arithmetic, plus `SUM`, `AVG`, `MIN`, `MAX`, `COUNT`
- Errors are values (`#DIV/0!`, `#VALUE!`, `#NAME?`) that pass through formulas that use them
- `Ast.refs`: the cells a formula reads, with ranges expanded and no duplicates (used for the dependency graph)
- `Coord`: `A1` ↔ (row, col), and rectangular ranges
- history in state.ml is working as our mutable reference for the state of the spreadhseet
- the frontend correctly draws arrows connecting dependant & dependee cells in a cycle

**Design choices**
- `eval` takes `lookup : Coord.t -> value`, so the evaluator doesn't depend on `Sheet` and can be tested with a fake sheet
- Function names are one generic token, so an unknown name is a `#NAME?` result, not a parse error
- Empty cells: 0 in arithmetic, skipped by functions
- Text inside a range is skipped; text passed straight to a function gives `#VALUE!`

**Not done yet**
- Leading zeros are accepted (`A01` reads as `A1`)

**Tests:** `test/test_interpreter.ml` (Formula & Evaluator)
Note - `parser.ml` is at 59.72%.
Menhir generates this file from our grammar, `parser.mly`.
Every grammar rule in `parser.mly` is tested.
We ignore the parser.ml coverage in our final coverage report

**AI Usage:**
- My guy Claude has been the most helpful with giving skeletons of code to work with and providing test cases to close in on completing the coverage
- CHATGPT & Claude did the frontend and worked out how to make the api calls when an event was triggered like updates and resizing

## Dependency graph, sheet, and undo/redo (Aiden)

**Files:** `src/depgraph/depgraph.ml(i)`, `src/camlsheet/sheet.ml(i)`, `src/camlsheet/history.ml(i)`

**Working**
- `Depgraph.Make (Key)`: a general dependency-graph library (functor) with no spreadsheet knowledge; works with any key that has `compare` (`Int`, `String`, `Coord`)
- `set_deps` / `remove` / `deps` / `dependents`, with forward and reverse maps kept in sync
- `recalc_plan`: finds every cell affected by an edit (DFS over reverse edges), then orders them so each cell comes after its inputs (Kahn's algorithm); cells in a cycle, or downstream of one, are reported separately
- `recalc_plan_many`: one plan for several changed cells at once (used for loading)
- `Sheet.set`: parses the input, updates the graph, and recomputes only the affected cells, in order; returns the cells whose display changed
- Clearing a cell removes it but keeps its graph edges, so cells that read it update to treat it as empty
- Circular references show `#CYCLE!` and never loop; breaking the cycle restores the values
- `Sheet.set_many`, `of_raw` / `to_raw` (rebuild a sheet from saved raw inputs), `in_range` (page load), `diff` (which cells differ between two sheets, for undo/redo responses)
- `History`: generic undo/redo over any persistent value (current state plus past and future stacks, with a size limit)

**Design choices**
- Everything is persistent: `set` returns a new sheet and the old one is unchanged, so undo just keeps old `Sheet.t` values; unchanged cells are shared between versions
- The graph stores both directions so "what depends on this cell" is a lookup, not a scan of the whole sheet
- Recalculation only touches cells downstream of the edit, not the whole sheet
- A cell that reads a `#CYCLE!` cell is also `#CYCLE!`, even when it is recomputed for some other reason, so results don't depend on the order edits were made
- Standard library only (`Map.Make`, `Set.Make`); the DFS and Kahn's loop use explicit lists, so a 100,000-cell chain doesn't overflow the stack

**Not done yet**
- Hooking `Sheet` and `History` into the Dream server (`Sheet.t History.t` as the server state; undo/redo replies use `Sheet.diff`), together with Nikay

**Tests:** `test/test_depgraph.ml`, `test/test_sheet.ml`, `test/test_history.ml`

**AI Usage:**
- Claude helped to strategize some design decisions and was particularly helpful for ensuring I could cover edge cases in the test files.

## Coordinates, JSON, persistence, and server (Nikay)

**Files:** `src/json.ml(i)`, `src/persistence.ml(i)`, `server/`

**Working**
- JSON serialization of spreadsheet cells, including their coordinates, raw input, evaluated values, and value types
- JSON deserialization with input validation and error handling
- Serialization of changed cells, including cells affected by dependency updates and cells that have been cleared
- Spreadsheet persistence through JSON files
- Saving and loading spreadsheet data with error handling
- Initial Dream server structure

**Design choices**
- JSON serialization is separated from persistence to keep module responsibilities distinct.
- Persistence stores raw cell inputs rather than evaluated values, allowing formulas and dependencies to be reconstructed when a spreadsheet is loaded.
- Result types are used to communicate serialization, validation, and file operation errors.
- The core spreadsheet logic is separated from the server and frontend, allowing it to be tested independently.

**Not done yet**
- Complete Dream API endpoints and server state management
- Connect the backend to the frontend
- Integrate spreadsheet editing, undo, redo, saving, and loading through the API

**Tests:** `test/test_json.ml`, `test/test_persistence.ml`

## Frontend (Nikay)

**Files:** `frontend/src/App.res`, `frontend/src/components/`, `frontend/src/utils/`, `frontend/src/global.css`

**Working**
- Frontend initialized using ReScript, React, and Vite
- Modular component architecture
- Header with Save and Load buttons
- Toolbar with Undo and Redo buttons and an interactive sheet dimensions control
- Formula bar with a dynamic cell reference display and input field
- Reusable spreadsheet cell component
- Interactive cell selection and highlighting
- Dynamic highlighting of selected row and column headers
- Multi-letter column labels (AA, AB, AC, etc.)
- Independent horizontal and vertical grid scrolling
- Sticky row and column headers
- Adjustable spreadsheet dimensions through a popover with Apply and Cancel controls
- Validation of positive integer spreadsheet dimensions
- Automatic adjustment of the selected cell when resizing the spreadsheet
- Keyboard navigation using arrow keys, Enter, and Tab
- Boundary handling to prevent keyboard navigation outside the spreadsheet
- Reusable coordinate utility functions
- Reusable icon bindings through Lucide React

**Design choices**
- The interface is divided into reusable components with distinct responsibilities.
- Spreadsheet rows and cells are generated programmatically rather than hardcoded.
- Array transformations are used to generate React elements.
- Shared React state is maintained in the parent spreadsheet component to synchronize cell selection, sheet dimensions, and child components.
- Pure coordinate utility functions are used for generating column labels, converting coordinates to A1-style references, and handling cell navigation.
- Recursion is used to generate multi-letter column labels.
- Temporary state is used in the dimensions popover so that changes are only applied when the user clicks Apply.
- Pattern matching and option types are used to handle keyboard events and dimension validation.
- The frontend is responsible for user interaction and rendering, while the OCaml backend is responsible for formula evaluation, dependency management, spreadsheet state, and persistence.

**Not done yet**
- Automatic scrolling to the selected cell during keyboard navigation
- Multi-cell selection
- Direct cell editing
- Formula bar editing and value synchronization
- Maximum spreadsheet dimension limits
- Backend API integration
- Displaying evaluated cell values and updating dependent cells
- Functional Undo, Redo, Save, and Load buttons
- Automated frontend testing

**If you wanna test it**

    cd frontend
    npm install
    npx rescript build
    npm run dev

**AI Usage:**
- ChatGPT was used to support learning ReScript, help wit debugging, and generate test cases


## Testing and Code Coverage

The project currently has 99 passing tests across seven test suites.

Code coverage was measured using `bisect_ppx_ng`.

- Overall instrumented backend library coverage: 81.76%
- Coordinate module: 94.12%
- JSON module: 93.55%
- Persistence module: 100%
- Dependency graph module: 100%
- History module: 91.67%
- Sheet module: 96.47%
- Formula module: 100%

The coverage report includes generated lexer and parser code.
Frontend and server functionality are not yet included in the
coverage report.

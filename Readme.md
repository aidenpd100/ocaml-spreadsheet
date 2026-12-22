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
- `Sheet.set_many`, `of_raw` / `to_raw` (rebuild a sheet from saved raw inputs), `in_range` (page load), `diff` (which cells differ between two sheets, for undo/redo and load responses)
- `History`: generic undo/redo over any persistent value (current state plus past and future stacks, with a size limit); used by the server through `State` to hold the sheet's history

**Design choices**
- Everything is persistent: `set` returns a new sheet and the old one is unchanged, so undo just keeps old `Sheet.t` values; unchanged cells are shared between versions
- The graph stores both directions so "what depends on this cell" is a lookup, not a scan of the whole sheet
- Recalculation only touches cells downstream of the edit, not the whole sheet
- Kahn's algorithm runs only on the affected cells and counts only inputs that are also being recomputed; inputs outside that set haven't changed, so nothing waits on them
- A cell that reads a `#CYCLE!` cell is also `#CYCLE!`, even when it is recomputed for some other reason, so results don't depend on the order edits were made
- Each formula is parsed once, when its cell is edited; the AST is stored in the cell and re-evaluated when inputs change
- `History` is polymorphic (`'a History.t`), so it has no dependency on `Sheet`
- Standard library only (`Map.Make`, `Set.Make`); the DFS and Kahn's loop use explicit lists, so a 100,000-cell chain doesn't overflow the stack

**Algorithmic complexity** (n = cells with edges, d = cells a formula reads)
- `set_deps`: O(d log n)
- `recalc_plan`: O((R + E) log n), where R is the number of affected cells and E the number of edges between them, so the cost depends on the size of the change, not the size of the sheet
- `History.undo` / `redo`: O(1); storing past sheets costs memory proportional to what changed, because persistent maps share structure
- `Sheet.diff` and `Sheet.in_range`: O(number of stored cells)

**Known limitations**
- Copy/paste with relative references (a stretch goal) was not implemented

**Tests:** `test/test_depgraph.ml`, `test/test_sheet.ml`, `test/test_history.ml`
- Depgraph: unit tests for edge updates, chains, diamonds, self-loops, cycles and cells downstream of them, breaking a cycle, and a 100,000-cell chain; QCheck properties on random graphs: forward and reverse maps always agree, the latest `set_deps` wins, and every plan contains exactly the affected keys in a valid topological order
- Sheet: the Design.md mock-use scenarios (chains, ranges, every error type, cycles, clearing a referenced cell, save/load, `diff`); QCheck property that random edits applied one at a time give the same values as rebuilding the sheet from scratch
- History: undo/redo order, redo cleared by a new edit, the history limit, and a QCheck property that undoing a push restores the previous state

**AI Usage:**
- Claude helped to strategize some design decisions and was particularly helpful for ensuring I could cover edge cases in the test files.

## Coordinates, JSON, persistence, and server (Nikay)

**Files:** `src/json.ml(i)`, `src/persistence.ml(i)`, `server/main.ml`, `server/routes.ml`

**Working**
- Coordinate creation and validation, conversion between A1-style references and zero-indexed coordinates, and rectangular range generation
- Support for multi-letter column references and rejection of invalid coordinates, including references with leading zeros
- JSON serialization of spreadsheet cells, including coordinates, raw inputs, evaluated values, and value types
- JSON deserialization with input validation and error handling
- Serialization of affected cells, including dependent cells and cells that have been cleared
- Spreadsheet persistence through JSON serialization and deserialization
- Saving and loading spreadsheet data with error handling
- Dream HTTP server with API endpoints for retrieving individual cells and cell ranges, updating cells, undo, redo, saving, loading, retrieving history availability, and checking server health
- Integration with `Sheet` and `State` to manage spreadsheet updates and history
- Asynchronous request handling using Lwt and `let%lwt`
- HTTP error responses for invalid coordinates, malformed JSON, invalid spreadsheet data, and unavailable history operations

**Design choices**
- JSON serialization is separated from persistence to keep module responsibilities distinct.
- Persistence stores raw cell inputs rather than evaluated values, allowing formulas and dependencies to be reconstructed when a spreadsheet is loaded.
- Result and option types are used to communicate validation, serialization, and file operation errors.
- The Dream server acts as an intermediary between the frontend and the spreadsheet engine without implementing spreadsheet calculations itself.
- Cell updates return only affected cells rather than the entire spreadsheet, reducing unnecessary data transmission.
- Undo, redo, and load operations use `Sheet.diff` to determine which cells need to be updated on the frontend.
- Loading a spreadsheet replaces the current spreadsheet and resets its undo/redo history only after successful validation.
- JSON provides a consistent communication format between the OCaml backend and ReScript frontend.
- The core spreadsheet logic is separated from the server and frontend, allowing it to be tested independently.

**Tests:** `test/test_json.ml`, `test/test_persistence.ml`

## Frontend (Nikay)

**Files:** `frontend/src/App.res`, `frontend/src/components/`, `frontend/src/utils/`, `frontend/src/global.css`

**Working**
- Frontend implemented using ReScript, React, and Vite
- Modular component architecture with reusable components for the header, toolbar, formula bar, grid, cells, and sheet dimensions popover
- Interactive cell selection, multi-cell drag selection, and Shift-click selection
- Dynamic highlighting of selected row and column headers
- Multi-letter column labels (AA, AB, AC, etc.)
- Independent horizontal and vertical grid scrolling with sticky row and column headers
- Adjustable spreadsheet dimensions through a popover with Apply and Cancel controls
- Dimension validation with a maximum of 500 rows, 100 columns, and 10,000 total cells
- Automatic adjustment of selected coordinates when resizing the spreadsheet
- Keyboard navigation using arrow keys, Enter, and Tab, with boundary handling
- Direct cell editing through double-clicking or typing into a selected cell
- Cell clearing using Backspace or Delete
- Committing edits using Enter, Tab, or clicking away, and cancelling edits using Escape
- Formula bar editing and synchronization with the selected cell
- Highlighting cells referenced by formulas
- Inserting individual cell references and rectangular ranges into formulas through clicking and dragging
- Backend API integration using the browser Fetch API
- Displaying evaluated cell values and updating dependent cells following spreadsheet operations
- Functional Undo and Redo buttons that are enabled or disabled based on backend history availability
- Saving spreadsheets as downloadable JSON files and loading spreadsheets from local JSON files
- Dismissible error banners for failed API requests, invalid files, and unsuccessful spreadsheet operations
- Reusable coordinate, dimension validation, JSON decoding, API, and file handling utilities
- Reusable icon bindings through Lucide React

**Design choices**
- The interface is divided into reusable components with distinct responsibilities.
- Spreadsheet rows and cells are generated programmatically using higher-order array functions rather than hardcoded.
- Shared React state is maintained in `Spreadsheet.res` to synchronize cell selection, editing, dimensions, history availability, and child components.
- Two persistent maps store raw cell inputs and evaluated cell values separately, allowing the formula bar to display original formulas while the grid displays evaluated results.
- `Array.reduce` is used to incorporate affected cells returned by the backend into the persistent maps.
- React state setters trigger re-rendering when spreadsheet data changes.
- Callback functions are passed through component props to handle user interactions while keeping shared state in the parent component.
- Temporary editing state allows users to modify or cancel inputs without sending an API request for every keystroke. Completed edits are submitted only when the raw contents have changed.
- React refs retain the current editing coordinate, draft input, and formula drag information across renders.
- Pure coordinate utility functions are used for generating column labels, converting coordinates to A1-style references, and handling cell navigation.
- Recursion is used to generate multi-letter column labels.
- Temporary state is used in the dimensions popover so that changes are only applied when the user clicks Apply.
- Pattern matching, option types, and result types are used to handle keyboard events, JSON decoding, validation, and API errors.
- The frontend is responsible for user interaction and rendering, while the OCaml backend is responsible for formula evaluation, dependency management, authoritative spreadsheet state, and persistence.

**Frontend and backend communication**
- `Api.res` handles HTTP requests and parses backend JSON responses, returning a result based on the HTTP status.
- `CellData.res` validates cell-related JSON responses and converts them into typed ReScript records.
- `Spreadsheet.res` coordinates frontend operations, invokes API functions, and processes their results.
- When a user commits an edit, `Spreadsheet.res` calls `Api.updateCell`, which sends the raw cell input to the Dream server.
- The backend updates the spreadsheet, recalculates affected cells, and returns them as JSON.
- The API decodes the response using `CellData`, and `Spreadsheet.res` uses `applyCells` to update its persistent maps and trigger the grid to re-render.
- Undo, redo, and load operations use the same affected-cell update mechanism.
- `FileUtils.res` handles browser-based file selection, JSON parsing, and file downloads.

**Algorithmic complexity**
- Updating the frontend maps for k affected cells takes approximately O(k log(n + k + 1)) time, where n is the number of entries already stored in the maps.
- Rendering the grid scales with the number of rows and columns, since cells are generated programmatically for the entire visible sheet configuration.
- Dimension limits are enforced to prevent excessively large grids from affecting frontend performance.
- Returning affected cells instead of the entire spreadsheet reduces the amount of data transmitted between the frontend and backend.

**Testing**
- Manual integration testing of cell editing, keyboard navigation, formula references, dimension validation, dependent cell updates, undo/redo, saving, loading, and error handling.
- Tested malformed JSON files, invalid spreadsheet structures, unavailable backend connections, and invalid spreadsheet dimensions.

**Known limitations**
- The grid does not use virtualization.
- Resizing changes the displayed spreadsheet dimensions rather than deleting cells outside the new dimensions.
- Formula references selected through clicking or dragging are appended to the current draft rather than inserted at the cursor position.
- API requests are asynchronous but are not managed through a dedicated request queue.
- Automated frontend and HTTP endpoint tests are not currently implemented.

**Running the frontend and backend**

From the root of the repository:

```bash
cd frontend
npm install
npx rescript build
npm run dev:all
```

Open `http://localhost:5173` in a browser.

The `dev:all` command starts the Dream backend, Vite development server, and ReScript compiler in watch mode. Vite proxies API requests to the Dream backend.

**AI Usage:**
- ChatGPT was used to support learning ReScript, generate code skeletons, debug errors, develop test cases, and assist with documentation.

## Testing and Code Coverage

The project currently has 99 passing tests across seven test suites.

Code coverage was measured using `bisect_ppx_ng`.

- Overall instrumented backend library coverage: 84.33%
- Coordinate module: 94.12%
- JSON module: 100%
- Persistence module: 100%
- Dependency graph module: 100%
- History module: 91.67%
- Sheet module: 96.47%
- Formula module: 100%

The coverage report includes generated lexer and parser code.
Frontend and server functionality are not yet included in the
coverage report.

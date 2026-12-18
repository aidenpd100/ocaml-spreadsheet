@react.component
let make = () => {
    let (selectedCell, setSelectedCell) = React.useState(
        () => Coord.create(0, 0)
    )

    let (canUndo, setCanUndo) = React.useState(() => false)
    let (canRedo, setCanRedo) = React.useState(() => false)
    let (numRows, setNumRows) = React.useState(() => 26)
    let (numCols, setNumCols) = React.useState(() => 26)
    let (isEditing, setIsEditing) = React.useState(() => false)
    let (hasDraft, setHasDraft) = React.useState(() => false)
    let (errorMessage, setErrorMessage) = React.useState ((): option<string> => None)

    let (selectionEnd, setSelectionEnd) = React.useState(
        () => Coord.create(0, 0)
    )

    let (cells, setCells) = React.useState(
        () => Belt.Map.String.empty
    )

    let (cellValues, setCellValues) = React.useState(
        () => Belt.Map.String.empty
    )

    let (draftText, setDraftText) = React.useState(() => "")
    let editingRef = React.useRef(None)
    let draftRef = React.useRef("")

    // Store the starting coordinate and original draft during a formula drag
    let formulaDragRef = React.useRef(None)

    // Display an application error with its operation context
    let showError = (operation: string, error: JSON.t) => {
        let message = Api.getErrorMessage(error)
        setErrorMessage(_ => Some(operation ++ ": " ++ message))
    }

    // Apply raw and evaluated cell data returned by the backend
    let applyCells = (updatedCells: array<CellData.t>) => {
        setCells(previous =>
            Array.reduce(updatedCells, previous, (acc, cell) =>
                acc->Belt.Map.String.set(cell.coord, cell.raw)
            )
        )

        setCellValues(previous =>
            Array.reduce(updatedCells, previous, (acc, cell) =>
                acc->Belt.Map.String.set(cell.coord, cell.value)
            )
        )
    }

    // Retrieve undo and redo availability
    let refreshHistory = async () => {
        let result = await Api.getHistory()

        switch result {
        | Ok(data) =>
            switch JSON.Decode.object(data) {
            | Some(obj) =>
                let undo = Dict.get(obj, "can_undo")
                    ->Option.flatMap(JSON.Decode.bool)
                    ->Option.getOr(false)

                let redo = Dict.get(obj, "can_redo")
                    ->Option.flatMap(JSON.Decode.bool)
                    ->Option.getOr(false)

                setCanUndo(_ => undo)
                setCanRedo(_ => redo)

            | None => ()
            }

        | Error(error) =>
            showError("Unable to retrieve history", error)
        }
    }

    // Update a cell and all affected cells
    let updateCell = async (coord: Coord.t, raw: string) => {
        let result = await Api.updateCell(Coord.toA1(coord), raw)

        switch result {
        | Ok(updatedCells) =>
            applyCells(updatedCells)
            await refreshHistory()

        | Error(error) =>
            showError("Unable to update " ++ Coord.toA1(coord), error)
        }
    }

    // Retrieve cells within the current spreadsheet dimensions
    let fetchCells = async () => {
        let lastCoord = Coord.create(numRows - 1, numCols - 1)

        let result = await Api.getCells(
            ~from="A1",
            ~to_=Coord.toA1(lastCoord),
        )

        switch result {
        | Ok(data) => applyCells(data)
        | Error(error) =>
            showError("Unable to retrieve cells", error)
        }
    }

    React.useEffect2(() => {
        let _ = fetchCells()
        None
    }, (numRows, numCols))

    React.useEffect0(() => {
        let _ = refreshHistory()
        None
    })

    // Raw text currently stored in the selected cell
    let committedText = cells
        ->Belt.Map.String.get(Coord.toA1(selectedCell))
        ->Option.getOr("")

    // Display the draft while editing
    let selectedText = hasDraft ? draftText : committedText
    
    // Determine whether the user is actively editing a formula
    let isFormulaEditing = hasDraft && String.startsWith(draftText, "=")
    

    // Highlight cells referenced by the selected formula
    let referenced = Refs.referencedCells(selectedText)

    // Start editing without modifying committed cell data
    let startEdit = (text: string) => {
        editingRef.current = Some(selectedCell)
        draftRef.current = text
        setDraftText(_ => text)
        setHasDraft(_ => true)
        setIsEditing(_ => true)
    }

    // Update temporary text while typing
    let handleEdit = (text: string) => {
        draftRef.current = text
        setDraftText(_ => text)
    }

    // Start selecting a formula reference and preserve the original draft
    let startFormulaDrag = (coord: Coord.t) => {
        let originalDraft = draftRef.current

        formulaDragRef.current = Some((coord, originalDraft))

        handleEdit(originalDraft ++ Coord.toA1(coord))
    }

    // Update the formula reference as the user drags across cells
    let extendFormulaDrag = (coord: Coord.t) => {
        switch formulaDragRef.current {
        | Some((startCoord, originalDraft)) =>
            let reference = if startCoord == coord {
                Coord.toA1(startCoord)
            } else {
                Coord.toA1(startCoord) ++ ":" ++ Coord.toA1(coord)
            }

            handleEdit(originalDraft ++ reference)

        | None => ()
        }
    }

    // Finish selecting a formula reference without committing the formula
    let stopFormulaDrag = () => {
        formulaDragRef.current = None
    }

    // Commit the completed edit to the backend
    let commitEdit = () => {
        formulaDragRef.current = None

        switch editingRef.current {
        | Some(coord) =>
            let raw = draftRef.current
            editingRef.current = None

            let previous = cells
                ->Belt.Map.String.get(Coord.toA1(coord))
                ->Option.getOr("")

            if raw != previous {
                let _ = updateCell(coord, raw)
            }

        | None => ()
        }

        setHasDraft(_ => false)
        setIsEditing(_ => false)
    }

    // Discard the draft without updating the backend
    let cancelEdit = () => {
        formulaDragRef.current = None
        editingRef.current = None
        setHasDraft(_ => false)
        setIsEditing(_ => false)
    }

    // Undo the most recent spreadsheet change
    let handleUndo = async () => {
        cancelEdit()

        let result = await Api.undo()

        switch result {
        | Ok(updatedCells) =>
            applyCells(updatedCells)
            await refreshHistory()

        | Error(error) =>
            showError("Unable to undo", error)
        }
    }

    // Redo the most recently undone change
    let handleRedo = async () => {
        cancelEdit()

        let result = await Api.redo()

        switch result {
        | Ok(updatedCells) =>
            applyCells(updatedCells)
            await refreshHistory()

        | Error(error) =>
            showError("Unable to redo", error)
        }
    }

    // Download the current spreadsheet as a JSON file
    let handleSave = async () => {
        let result = await Api.saveSheet()

        switch result {
        | Ok(data) =>
            FileUtils.downloadJson("camlsheet.json", data)

        | Error(error) =>
            showError("Unable to save spreadsheet", error)
        }
    }

    // Load spreadsheet data from a selected JSON file
    let handleLoad = () => {
        FileUtils.openJsonFile(result => {
            switch result {
            | Ok(data) =>
                let loadSpreadsheet = async () => {
                    let response = await Api.loadSheet(data)

                    switch response {
                    | Ok(updatedCells) =>
                        cancelEdit()
                        applyCells(updatedCells)
                        await refreshHistory()

                    | Error(error) =>
                        showError("Unable to load spreadsheet", error)
                    }
                }

                let _ = loadSpreadsheet()

            | Error(error) =>
                setErrorMessage(_ => Some("Unable to open file: " ++ error))
            }
        })
    }

    // Clear the selected cell
    let clearCell = () => {
        let _ = updateCell(selectedCell, "")
    }

    // Update the formula bar without opening the grid input
    let handleFormulaEdit = (text: string) => {
        switch editingRef.current {
        | None =>
            editingRef.current = Some(selectedCell)
            draftRef.current = text
            setDraftText(_ => text)
            setHasDraft(_ => true)

        | Some(_) =>
            handleEdit(text)
        }
    }

    // Commit any pending edit before changing selection
    let handleSelectCell = (coord: Coord.t) => {
        commitEdit()
        setSelectedCell(_ => coord)
        setSelectionEnd(_ => coord)
    }

    // Move only the far corner of the selection
    let handleExtendSelection = (coord: Coord.t) => {
        setSelectionEnd(_ => coord)
    }

    // Resize the spreadsheet and keep selection within bounds
    let handleResize = (rows: int, cols: int) => {
        switch Dimensions.validate(rows, cols) {
        | Ok() =>
            commitEdit()

            setNumRows(_ => rows)
            setNumCols(_ => cols)

            setSelectedCell(previous =>
                Coord.create(
                    min(previous.row, rows - 1),
                    min(previous.col, cols - 1)
                )
            )

            setSelectionEnd(previous =>
                Coord.create(
                    min(previous.row, rows - 1),
                    min(previous.col, cols - 1)
                )
            )

        | Error(message) =>
            setErrorMessage(_ => Some(message))
        }
    }

    <div className="spreadsheet">
        <Header
            onSave={() => {
                let _ = handleSave()
            }}
            onLoad={handleLoad}
        />

        {switch errorMessage {
        | Some(message) =>
            <div className="error-banner" role="alert">
                <span>
                    {React.string(message)}
                </span>
                <button
                    className="error-dismiss"
                    onClick={_ => setErrorMessage(_ => None)}
                    ariaLabel="Dismiss error"
                >
                    {React.string("×")}
                </button>
            </div>
        | None => React.null
        }}

        <ToolBar
            numRows={numRows}
            numCols={numCols}
            onResize={handleResize}
            canUndo={canUndo}
            canRedo={canRedo}
            onUndo={() => {
                let _ = handleUndo()
            }}
            onRedo={() => {
                let _ = handleRedo()
            }}
        />

        <FormulaBar
            selectedCell={selectedCell}
            value={selectedText}
            onEdit={handleFormulaEdit}
            onCommit={commitEdit}
            onCancel={cancelEdit}
        />

        <Grid
            selectedCell={selectedCell}
            onSelectCell={handleSelectCell}
            referenced={referenced}
            numRows={numRows}
            numCols={numCols}
            cellTexts={cells}
            cellValues={cellValues}
            draftText={draftText}
            isEditing={isEditing}
            onStartEdit={startEdit}
            onCancelEdit={cancelEdit}
            onStopEdit={commitEdit}
            onEdit={handleEdit}
            onClearCell={clearCell}
            selectionEnd={selectionEnd}
            onExtendSelection={handleExtendSelection}
            isFormulaEditing={isFormulaEditing}
            onStartFormulaDrag={startFormulaDrag}
            onExtendFormulaDrag={extendFormulaDrag}
            onStopFormulaDrag={stopFormulaDrag}
        />
    </div>
}
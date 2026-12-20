/*Allow the frontend to download and upload JSON files */

type element
type file
type fileList
type blob

@val
external createElement: string => element = "document.createElement"

@send
external click: element => unit = "click"

@set
external setType: (element, string) => unit = "type"

@set
external setAccept: (element, string) => unit = "accept"

@set
external setHref: (element, string) => unit = "href"

@set
external setDownload: (element, string) => unit = "download"

@set
external setOnChange: (element, unit => unit) => unit = "onchange"

@get
external getFiles: element => Nullable.t<fileList> = "files"

@send
external getFile: (fileList, int) => Nullable.t<file> = "item"

@send
external readText: file => promise<string> = "text"

type blobOptions = {
    @as("type") mimeType: string,
}

@new
external createBlob: (array<string>, blobOptions) => blob = "Blob"

@val
external createObjectURL: blob => string = "URL.createObjectURL"

@val
external revokeObjectURL: string => unit = "URL.revokeObjectURL"

let downloadJson = (filename: string, data: JSON.t) => {
    let content = JSON.stringify(data)

    let blob = createBlob(
        [content],
        {mimeType: "application/json"}
    )

    let url = createObjectURL(blob)
    let link = createElement("a")

    setHref(link, url)
    setDownload(link, filename)

    click(link)
    revokeObjectURL(url)
}

let openJsonFile = (
    onResult: result<JSON.t, string> => unit
) => {
    let input = createElement("input")

    setType(input, "file")
    setAccept(input, ".json,application/json")

    setOnChange(input, () => {
        switch getFiles(input)->Nullable.toOption {
        | Some(files) =>
            switch getFile(files, 0)->Nullable.toOption {
            | Some(file) =>
                let readFile = async () => {
                    let result = try {
                        let content = await readText(file)

                        let parsed = try {
                            Ok(JSON.parseOrThrow(content))
                        } catch {
                        | _ => Error("Invalid JSON file")
                        }

                        parsed
                    } catch {
                    | _ => Error("Unable to read file")
                    }

                    onResult(result)
                }

                let _ = readFile()

            | None => ()
            }

        | None => ()
        }
    })

    click(input)
}
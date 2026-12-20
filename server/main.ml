let () =
  Dream.run (*Starts the dream server*)
  @@ Dream.logger (*Logs incoming requests and their responses to the terminal*)
  @@ Dream.router [ (*Determines which handler should process an incoming request *)
    Dream.get "/api/cells" Routes.get_cells; (*These are the routes*)
    Dream.get "/api/cells/:coord" Routes.get_cell;
    Dream.put "/api/cells/:coord" Routes.update_cell;

    Dream.get "/api/save" Routes.save_sheet;
    Dream.post "/api/load" Routes.load_sheet;

    Dream.post "/api/undo" Routes.undo;
    Dream.post "/api/redo" Routes.redo;
    Dream.get "/api/history" Routes.get_history;

    Dream.get "/api/health_check" Routes.health_check;
  ]
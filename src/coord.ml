open Core

module T = struct
  type t = { row : int; col : int } [@@deriving compare, sexp]
end

include T
include Comparable.Make (T)

let letters_to_col_num (letters : string) : int =
  (* function that adds the letter value to the running column total*)
  let fold_fun (acc : int * int) (letter : char) : int * int =
    let running_col_num, index = acc in
    let letter_value = Char.to_int (Char.uppercase letter) - Char.to_int 'A' + 1 in
    (running_col_num + (letter_value * (Int.pow 26 index)), index + 1)
  in
  (* fold across the letters and accumulate a column position *)
  let col_num, _ = String.fold (String.rev letters) ~init:(0, 0) ~f:fold_fun in
  col_num


let col_num_to_letters (col_num : int) : string =
  let rec aux (n : int) : string =
    if Int.(n <= 0) then ""
    else
      let n' = n - 1 in
      let letter = Char.of_int_exn (Char.to_int 'A' + (n' mod 26)) in
      aux (n' / 26) ^ String.of_char letter
  in
  aux col_num

let of_a1 (cell_ref_str : string) =
  (* the leading letters are the column *)
  let letters = String.take_while cell_ref_str ~f:Char.is_alpha in
  (* everything after the letters should be the row number *)
  let digits = String.drop_prefix cell_ref_str (String.length letters) in
  (* converting column label to 1 based column index *)
  let col = letters_to_col_num letters in
  (* convert (digits, col) -> (row, col) 0 based *)
  match Int.of_string_opt digits with
  | Some row
    (* must be > 0 to be a valid row *)
    when Int.(row > 0)
         && (not (String.is_empty letters))             (* calling from lexer guarantees this is true *)
         && String.for_all digits ~f:Char.is_digit ->   (* calling from lexer guarantees this is true *)
    Some { row = row - 1; col = col - 1 }
  | _ -> None (* will only return None on invalid row numbers
                 when calling from lexer *)

let create_coord (row : int) (col : int) : t option =
  if Int.(row < 0 || col < 0) then
    None
  else 
    Some {row = row; col = col}

let get_row (coord : t) : int =
  coord.row

let get_col (coord : t) : int =
  coord.col

let to_a1 (coord: t) : string =
  let col_letters = col_num_to_letters (coord.col + 1) in
  let row_number = coord.row + 1 in
  Printf.sprintf "%s%d" col_letters row_number

let range (c1 : t) (c2 : t) : t list = 
  Int.(let min_row = Int.min c1.row c2.row in
  let max_row = Int.max c1.row c2.row in
  let min_col = Int.min c1.col c2.col in
  let max_col = Int.max c1.col c2.col in
  let rec aux row col acc =
    if row > max_row then List.rev acc
    else if col > max_col then aux (row + 1) min_col acc
    else aux row (col + 1) ({ row; col } :: acc)
  in
  aux min_row min_col [])
  

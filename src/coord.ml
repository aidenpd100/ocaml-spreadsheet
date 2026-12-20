open Core

(* Define the internal representation for coord and derive the comparison and sexp
functions required by Comparable.Make *)
module T = struct
  type t = { row : int; col : int } [@@deriving compare, sexp]
end

include T
include Comparable.Make (T)

(* This functions converst the spreadsheet column labels into 1 based column labels (versus 0 based) *)
let letters_to_col_num (letters : string) : int =
  (* function that adds the letter value to the running column total. 
    acc stores the running total for the coord and positional index and letter isthe current character
    being processed *)
  let fold_fun (acc : int * int) (letter : char) : int * int =
    (* calculates the positional contribution of the current letter and then adds
      it to the running total*)
    let running_col_num, index = acc in
    (* make it 1 based for the shifting logic to work out 
       ex if we did 0 base: (A: 0 * 26^whatever gives 0 so that doesn't help) *)
    let letter_value = Char.to_int (Char.uppercase letter) - Char.to_int 'A' + 1 in
    (running_col_num + (letter_value * (Int.pow 26 index)), index + 1)
  in
  (* fold across the letters and accumulate a column position *)
  (* reverse the string to process the least sig char first. String.fold  iterates over
    every char in the string while maintaining an accumulator, its takes a string, accumulator,
    and function as its parameters and then calls that function on every char in the string while
     updating the accumulator*)
  let col_num, _ = String.fold (String.rev letters) ~init:(0, 0) ~f:fold_fun in
  col_num

(* Converts a spreadsheet reference into (x,y) coordinates *)
let of_a1 (cell_ref_str : string) : t option =
  (* Gets the leading letters. The leading letters are the column *)
  let letters = String.take_while cell_ref_str ~f:Char.is_alpha in
  (* Gets the rows.Everything after the letters should be the row number *)
  let digits = String.drop_prefix cell_ref_str (String.length letters) in
  (* converting column label to 1 based column index *)
  let col = letters_to_col_num letters in

  (* this converts (digits, col) -> (row, col) 0 based *)
  (* we use opt version here in case someone calls this from not inside the lexer *)
  match Int.of_string_opt digits with
  | Some row
    (* the > is the coord compare so we have to specify that the row is to be treated as an int *)
    (* must be > 0 to be a valid row *)
    when Int.(row > 0)
         && (not (String.is_empty letters))             (* calling from lexer guarantees this is true *)
         && not (String.is_prefix digits ~prefix:"0")   (* no leading zeros: A01 is not A1 *)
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

(* converting coord to the string repr shown on the UI *)
let to_a1 (c : t) : string =
  (* n is the remaining zero based column and acc is the accumulator containing
  the current generated letters*)
  let rec col_letters n acc =
    (* example of whats going on here w/ example
      we have col : 56
      56 % 26 = 4
      4 up from 'A' is 'E'
      now our acc is 'E'
      and we shift down -> 56 (floor division) 26 = 2
      b/c floor division is 1 indexed - we account for that by having col -> 2 - 1 = 1
      1 % 26 = 1
      1 up from 'A' is 'B'
      now our acc is 'BE'
      then n goes to -1 and we're done
    *)
    if Int.(n < 0) then
      (* previous iteraion was the last letter *)
      acc
    else
      (* the remainder of n mod 26 corresponds to the next letter to add to the front *)
      let letter = Char.of_int_exn (Char.to_int 'A' + (n mod 26)) in
      (* add letter to front of col & shifting down for next iteration *)
      col_letters ((n / 26) - 1) (String.make 1 letter ^ acc)
  in
  (* computing the column letters and sticking it in front of the row nunber (1 indexed) *)
  (col_letters c.col "") ^ Int.to_string (c.row + 1)

(* ordering the row and col nums b/c range requires low to high. This gives the boundaries for the range *)
let order_coord_rows_and_cols (coord1 : t) (coord2 : t) : (int * int) * (int * int) =
  (Int.min coord1.row coord2.row, Int.max coord1.row coord2.row),
  (Int.min coord1.col coord2.col, Int.max coord1.col coord2.col)

let range (coord1 : t) (coord2 : t) : t list =
  (* ordering the coord corners *)
  let (min_row, max_row), (min_col, max_col) = order_coord_rows_and_cols coord1 coord2 in
  (* getting lists of ints for all numbers in range min to max for rows and cols *)
  let rows = List.range min_row (max_row + 1) in
  let cols = List.range min_col (max_col + 1) in
  (* matching row to col and mapping pairings to coords. Cartesian product.
  For one row you get a coordinate associated with every column *)
  List.concat_map rows ~f:(fun row -> List.map cols ~f:(fun col -> { row; col }))




  
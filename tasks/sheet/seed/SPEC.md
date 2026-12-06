# Spreadsheet evaluator

Implement the module `sheet.py` (Python 3, standard library only) with one public function:

    evaluate(cells: dict[str, str]) -> dict[str, object]

`cells` maps cell names to their raw content. The result has exactly the same keys and maps
each one to the value of that cell. `evaluate` never raises for input of the form described here.

## Cells

A cell name is one column letter `A`-`Z` followed by a row number from `1` to `99`, for example
`A1` or `Z99`. The names in `cells` are always valid and uppercase.

The raw content of a cell is one of:

| Content | Kind | Value |
|---|---|---|
| the empty string | empty | `None` |
| an optional `-`, digits, and an optional `.` followed by digits, such as `7` or `-2.5` | number | that number, as a `float` |
| anything starting with `=` | formula | a number or an error, see below |
| anything else | text | the same string |

A cell that is not in `cells` is empty.

## Formulas

After the `=`, a formula is an expression made of:

- number literals: digits with an optional decimal part, such as `12` or `0.5`;
- cell references, such as `B7`;
- the binary operators `+ - * /` with the usual precedence, left associative;
- unary `-` and `+`, which bind tighter than the binary operators: `2*-3` is `-6` and `--3` is `3`;
- parentheses;
- the function calls `SUM(...)`, `MIN(...)` and `MAX(...)`, with one or more arguments separated
  by commas. Each argument is either an expression or a range.

A range is two cell references separated by `:`, such as `A1:B3`. It denotes the rectangle that
has those two cells as opposite corners, whatever their order: `B3:A1` and `A3:B1` are the same
range as `A1:B3`. Ranges are only allowed as function arguments.

Spaces are allowed between tokens. Cell references and function names are case-insensitive:
`=sum(a1:a3)` is valid.

## Evaluation

1. A formula evaluates to a number or to an error. Arithmetic is done on floats.
2. A cell reference used anywhere except inside a range must refer to a number. An empty cell
   counts as `0`. A text cell makes the result `#VALUE!`.
3. Inside a range, empty cells and text cells are ignored.
4. `SUM` adds its values; `MIN` and `MAX` return the smallest and the largest. If no value is
   left after ignoring cells, the result is `0`.
5. Division by zero gives `#DIV/0!`.

## Errors

An error is one of the strings `#ERROR!`, `#CYCLE!`, `#DIV/0!` and `#VALUE!`.

1. A formula that does not follow the grammar above is `#ERROR!`. This includes unknown function
   names, references outside `A1`-`Z99` (such as `A0`, `A100` or `AA1`) and ranges used outside
   a function call. Such a formula references no cells.
2. A cell is in a cycle if its formula references itself, directly or through other cells.
   Every cell in a cycle is `#CYCLE!`. Cycles are determined by the references that appear in
   the formulas, not by their values: with `A1` = `=1/0+B1` and `B1` = `=A1`, both cells are
   `#CYCLE!`. A range references every cell of its rectangle.
3. Errors propagate: if a formula uses a cell whose value is an error, or a sub-expression that
   is an error, its result is that error. This also holds for error cells inside a range. When
   a formula meets more than one error, the result is the one that comes first reading the
   formula from left to right; the cells of a range are read row by row, from top to bottom,
   and from left to right within a row.

Rule 2 takes precedence over rule 3: a cell in a cycle is always `#CYCLE!`.

## Example

    evaluate({
        "A1": "10",
        "A2": "=A1*2",
        "A3": "note",
        "B1": "=SUM(A1:A3, 5)",
        "B2": "=A3+1",
        "C1": "=C1",
        "C2": "",
    })

returns

    {"A1": 10.0, "A2": 20.0, "A3": "note", "B1": 35.0, "B2": "#VALUE!", "C1": "#CYCLE!", "C2": None}

///|
/// A successive-form EDN reader over a supplied string.
/// Offsets and columns count UTF-16 code units; lines and columns start at one.
/// CRLF counts as one line ending. A reader never evaluates tag payloads.
pub struct Reader {
  input : String
  options : ReadOptions
  mut offset : Int32
  mut line : Int32
  mut column : Int32
  mut after_cr : Bool
  mut forms : Int32
}

///|
/// Create a reader, checking input length and nonnegative resource limits.
pub fn Reader::new(
  input : String,
  options? : ReadOptions,
) -> Reader raise EdnError {
  let options = options.unwrap_or(ReadOptions::default())
  let start : Location = { offset: 0, line: 1, column: 1, }
  if options.max_depth < 0 ||
    options.max_token_length < 0 ||
    options.max_input_length < 0 ||
    options.max_forms < 0 {
    raise ParseError("reader limits must be nonnegative", start)
  }
  if input.length() > options.max_input_length {
    raise ParseError("maximum input length exceeded", start)
  }
  { input, options, offset: 0, line: 1, column: 1, after_cr: false, forms: 0, }
}

///|
fn Reader::reader_location(self : Reader) -> Location {
  { offset: self.offset, line: self.line, column: self.column, }
}

///|
fn Reader::reader_error(self : Reader, message : String) -> EdnError {
  ParseError(message, self.reader_location())
}

///|
fn Reader::reader_peek(self : Reader) -> Int32 {
  if self.offset < self.input.length() {
    self.input.at(self.offset).to_int()
  } else {
    -1
  }
}

///|
// Advance exactly one UTF-16 unit, preserving stable source coordinates.
fn Reader::reader_advance(self : Reader) -> Unit {
  let code = self.reader_peek()
  if code >= 0 {
    self.offset += 1
    if code == 13 {
      self.line += 1
      self.column = 1
      self.after_cr = true
    } else if code == 10 {
      if !self.after_cr {
        self.line += 1
      }
      self.column = 1
      self.after_cr = false
    } else {
      self.column += 1
      self.after_cr = false
    }
  }
}

///|
fn Reader::reader_char(self : Reader) -> Char raise EdnError {
  match self.input.get_char(self.offset) {
    Some(char) => {
      self.reader_advance()
      if char.to_int() > 0xFFFF {
        self.reader_advance()
      }
      char
    }
    None => raise self.reader_error("expected a valid Unicode character")
  }
}

///|
fn reader_whitespace(code : Int32) -> Bool {
  code == 44 ||
  (code >= 0 && code < 0xD800 && code.unsafe_to_char().is_whitespace()) ||
  (code > 0xDFFF && code <= 0xFFFF && code.unsafe_to_char().is_whitespace())
}

///|
fn reader_delimiter(code : Int32) -> Bool {
  code < 0 ||
  reader_whitespace(code) ||
  (match code {
    34 | 40 | 41 | 59 | 91 | 92 | 93 | 123 | 125 => true
    _ => false
  })
}

///|
fn Reader::reader_skip_space(self : Reader) -> Unit raise EdnError {
  while true {
    let code = self.reader_peek()
    if reader_whitespace(code) {
      self.reader_advance()
    } else if code == 59 {
      while self.reader_peek() >= 0 &&
            self.reader_peek() != 10 &&
            self.reader_peek() != 13 {
        ignore(self.reader_char())
      }
    } else {
      break
    }
  }
}

///|
fn Reader::reader_check_token(
  self : Reader,
  start : Int32,
) -> Unit raise EdnError {
  if self.offset - start > self.options.max_token_length {
    raise self.reader_error("maximum token length exceeded")
  }
}

///|
fn Reader::reader_token(self : Reader, start : Int32) -> String raise EdnError {
  while !reader_delimiter(self.reader_peek()) {
    ignore(self.reader_char())
    self.reader_check_token(start)
  }
  self.input[start:self.offset].to_owned()
}

///|
fn Reader::reader_nesting(self : Reader, depth : Int32) -> Unit raise EdnError {
  if depth >= self.options.max_depth {
    raise self.reader_error("maximum nesting depth exceeded")
  }
}

///|
fn reader_hex(code : Int32) -> Int32 {
  if code >= 48 && code <= 57 {
    code - 48
  } else if code >= 65 && code <= 70 {
    code - 55
  } else if code >= 97 && code <= 102 {
    code - 87
  } else {
    -1
  }
}

///|
fn Reader::reader_unicode_escape(self : Reader) -> Int32 raise EdnError {
  let mut value = 0
  for _ in 0..<4 {
    let digit = reader_hex(self.reader_peek())
    if digit < 0 {
      raise self.reader_error("Unicode escape requires four hexadecimal digits")
    }
    value = value * 16 + digit
    self.reader_advance()
  }
  value
}

///|
fn Reader::reader_string(self : Reader) -> Value raise EdnError {
  let start = self.offset
  self.reader_advance()
  self.reader_check_token(start)
  let output = StringBuilder()
  while true {
    match self.reader_peek() {
      -1 => raise self.reader_error("unterminated string")
      34 => {
        self.reader_advance()
        self.reader_check_token(start)
        return Text(output.to_string())
      }
      92 => {
        self.reader_advance()
        let escaped = self.reader_peek()
        if escaped < 0 {
          raise self.reader_error("unterminated string escape")
        }
        self.reader_advance()
        match escaped {
          34 => output.write_char('"')
          92 => output.write_char('\\')
          98 => output.write_char('\b')
          102 => output.write_char('\u000c')
          110 => output.write_char('\n')
          114 => output.write_char('\r')
          116 => output.write_char('\t')
          117 => {
            let first = self.reader_unicode_escape()
            if first >= 0xD800 && first <= 0xDBFF {
              if self.reader_peek() != 92 {
                raise self.reader_error(
                  "high surrogate requires a low surrogate escape",
                )
              }
              self.reader_advance()
              if self.reader_peek() != 117 {
                raise self.reader_error(
                  "high surrogate requires a low surrogate escape",
                )
              }
              self.reader_advance()
              let second = self.reader_unicode_escape()
              if second < 0xDC00 || second > 0xDFFF {
                raise self.reader_error("invalid low surrogate")
              }
              output.write_char(
                (0x10000 + (first - 0xD800) * 0x400 + second - 0xDC00).unsafe_to_char(),
              )
            } else if first >= 0xDC00 && first <= 0xDFFF {
              raise self.reader_error("unpaired low surrogate")
            } else {
              output.write_char(first.unsafe_to_char())
            }
          }
          _ => raise self.reader_error("unsupported string escape")
        }
      }
      _ => output.write_char(self.reader_char())
    }
    self.reader_check_token(start)
  } nobreak {
    raise self.reader_error("unterminated string")
  }
}

///|
fn Reader::reader_character(self : Reader) -> Value raise EdnError {
  let start = self.offset
  self.reader_advance()
  if self.reader_peek() < 0 {
    raise self.reader_error("character literal requires a character")
  }
  let token_start = self.offset
  let first = self.reader_char()
  if first.is_whitespace() {
    raise self.reader_error("backslash cannot be followed by whitespace")
  }
  // A delimiter immediately following the backslash is the character itself.
  if reader_delimiter(first.to_int()) {
    self.reader_check_token(start)
    return Character(first)
  }
  ignore(self.reader_token(token_start))
  self.reader_check_token(start)
  let token = self.input[token_start:self.offset].to_owned()
  let char = match token {
    "newline" => '\n'
    "return" => '\r'
    "space" => ' '
    "tab" => '\t'
    _ =>
      if token.length() == first.utf16_len() {
        first
      } else if token.length() == 5 && token.at(0).to_int() == 117 {
        let mut scalar = 0
        for index in 1..<5 {
          let digit = reader_hex(token.at(index).to_int())
          if digit < 0 {
            raise self.reader_error("invalid Unicode character literal")
          }
          scalar = scalar * 16 + digit
        }
        if scalar >= 0xD800 && scalar <= 0xDFFF {
          raise self.reader_error("character literal cannot be a surrogate")
        }
        scalar.unsafe_to_char()
      } else {
        raise self.reader_error("unsupported character literal")
      }
  }
  Character(char)
}

///|
fn Reader::reader_required(
  self : Reader,
  depth : Int32,
) -> Value raise EdnError {
  match self.reader_next(depth, -1) {
    Some(value) => value
    None => raise self.reader_error("expected a form")
  }
}

///|
fn Reader::reader_collection(
  self : Reader,
  depth : Int32,
  closing : Int32,
  kind : Int32,
) -> Value raise EdnError {
  self.reader_nesting(depth)
  self.reader_advance()
  let values : Array[Value] = []
  while self.reader_next(depth + 1, closing) is Some(value) {
    values.push(value)
  }
  match kind {
    0 => List(values)
    1 => Vector(values)
    2 => {
      if values.length() % 2 != 0 {
        raise self.reader_error("map requires an even number of forms")
      }
      let entries : Array[(Value, Value)] = []
      let seen : @hashset.HashSet[Value] = @hashset.HashSet([])
      for index = 0; index < values.length(); index = index + 2 {
        let key = values[index]
        if !seen.insert_and_check(key) {
          raise self.reader_error("duplicate map key")
        }
        entries.push((key, values[index + 1]))
      }
      Map(entries)
    }
    _ => {
      let seen : @hashset.HashSet[Value] = @hashset.HashSet([])
      for value in values {
        if !seen.insert_and_check(value) {
          raise self.reader_error("duplicate set element")
        }
      }
      Set(values)
    }
  }
}

///|
// `closing` is -1 at top level; collection readers consume their own closer.
// Discards loop here so #_ #_ 1 2 consumes both 1 and 2, including in a tag.
fn Reader::reader_next(
  self : Reader,
  depth : Int32,
  closing : Int32,
) -> Value? raise EdnError {
  while true {
    self.reader_skip_space()
    let code = self.reader_peek()
    if code < 0 {
      if closing >= 0 {
        raise self.reader_error("unterminated collection")
      }
      return None
    }
    if closing >= 0 && code == closing {
      self.reader_advance()
      return None
    }
    if code == 41 || code == 93 || code == 125 {
      raise self.reader_error("unexpected collection delimiter")
    }
    if self.forms >= self.options.max_forms {
      raise self.reader_error("maximum form count exceeded")
    }
    self.forms += 1
    match code {
      34 => return Some(self.reader_string())
      92 => return Some(self.reader_character())
      40 => return Some(self.reader_collection(depth, 41, 0))
      91 => return Some(self.reader_collection(depth, 93, 1))
      123 => return Some(self.reader_collection(depth, 125, 2))
      35 => {
        let location = self.reader_location()
        self.reader_advance()
        if self.reader_peek() == 123 {
          return Some(self.reader_collection(depth, 125, 3))
        }
        self.reader_nesting(depth)
        if self.reader_peek() == 95 {
          self.reader_advance()
          ignore(self.reader_required(depth + 1))
          continue
        }
        let start = self.offset
        let tag = self.reader_token(start)
        if !valid_symbol(tag) ||
          tag == "nil" ||
          tag == "true" ||
          tag == "false" ||
          !(tag.get_char(0) is Some(first) &&
          (first.is_ascii_alphabetic() || atom_unicode_letter(first))) {
          raise ParseError("unsupported dispatch or invalid tag name", location)
        }
        if self.options.reject_unknown_tags && tag != "inst" && tag != "uuid" {
          raise ParseError("unknown tag is disabled", location)
        }
        let value = self.reader_required(depth + 1)
        if validate_tag(tag, value) is Some(message) {
          raise ParseError(message, location)
        }
        return Some(Tagged(tag, value))
      }
      39 | 64 | 94 | 96 | 126 =>
        raise self.reader_error("Clojure reader extension is not standard EDN")
      _ => {
        let location = self.reader_location()
        let start = self.offset
        let token = self.reader_token(start)
        match atom_value(token) {
          Ok(value) => return Some(value)
          Err(message) => raise ParseError(message, location)
        }
      }
    }
  } nobreak {
    None
  }
}

///|
/// Return the next form, or `None` after whitespace/comments/discards at EOF.
pub fn Reader::next(self : Reader) -> Value? raise EdnError {
  self.reader_next(0, -1)
}

///|
/// Read exactly one form. Empty input and additional forms are errors.
/// Trailing comments and discards are read and validated before returning.
pub fn read_one(input : String, options? : ReadOptions) -> Value raise EdnError {
  let reader = Reader::new(input, options?)
  let value = reader.reader_required(0)
  if reader.next() is Some(_) {
    raise reader.reader_error("expected exactly one form; found trailing input")
  }
  value
}

///|
/// Read every form; empty input returns an empty array.
pub fn read_all(
  input : String,
  options? : ReadOptions,
) -> Array[Value] raise EdnError {
  let reader = Reader::new(input, options?)
  let values : Array[Value] = []
  while reader.next() is Some(value) {
    values.push(value)
  }
  values
}

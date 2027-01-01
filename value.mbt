///|
/// EDN values retain their collection and numeric categories.
/// Big integers and exact decimals use lossless, validated decimal text.
/// Collection arrays are caller-owned; do not mutate values used as hash keys.
#derive(@debug.Debug)
pub(all) enum Value {
  Nil
  Bool(Bool)
  Text(String)
  Character(Char)
  Symbol(String)
  Keyword(String)
  Integer(Int64)
  BigInteger(String)
  Float(Double)
  Decimal(String)
  List(Array[Value])
  Vector(Array[Value])
  Map(Array[(Value, Value)])
  Set(Array[Value])
  Tagged(String, Value)
}

///|
/// UTF-16 offset (zero-based), line and column (one-based).
#derive(Eq, @debug.Debug)
pub(all) struct Location {
  offset : Int32
  line : Int32
  column : Int32
}

///|
/// Structured reader failures and validation failures from the writer.
#derive(Eq, @debug.Debug)
pub(all) suberror EdnError {
  ParseError(String, Location)
  WriteError(String)
}

///|
/// Reader budgets include nested values and discarded input.
#derive(Eq, @debug.Debug)
pub(all) struct ReadOptions {
  max_depth : Int32
  max_token_length : Int32
  max_input_length : Int32
  max_forms : Int32
  reject_unknown_tags : Bool
}

///|
pub extend Value with Eq::{equal, not_equal}

///|
pub extend Value with Hash::{hash, hash_combine}

///|
pub extend Location with Eq::{equal, not_equal}

///|
pub extend EdnError with Eq::{equal, not_equal}

///|
pub extend ReadOptions with Eq::{equal, not_equal}

///|
pub extend Value with @debug.Debug::{to_repr}

///|
pub extend Location with @debug.Debug::{to_repr}

///|
pub extend EdnError with @debug.Debug::{to_repr}

///|
pub extend ReadOptions with @debug.Debug::{to_repr}

///|
/// Human-readable diagnostics; callers can also match structured constructors.
pub fn EdnError::to_string(self : EdnError) -> String {
  match self {
    ParseError(message, location) =>
      "EDN parse error at line \{location.line}, column \{location.column} (offset \{location.offset}): " +
      message
    WriteError(message) => "EDN write error: " + message
  }
}

///|
/// Defaults: 128 levels, 64 KiB tokens, 1 MiB input, 100,000 forms.
pub fn ReadOptions::default() -> ReadOptions {
  {
    max_depth: 128,
    max_token_length: 65536,
    max_input_length: 1048576,
    max_forms: 100000,
    reject_unknown_tags: false,
  }
}

///|
fn value_sequence_equal(a : Array[Value], b : Array[Value]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i = 0; i < a.length(); i = i + 1 {
    if a[i] != b[i] {
      return false
    }
  }
  true
}

///|
fn value_number_key(text : String, suffix : String) -> String {
  match atom_value(text + suffix) {
    Ok(BigInteger(n)) | Ok(Decimal(n)) => n
    _ => text
  }
}

///|
/// Numeric categories remain distinct. Lists and vectors compare as sequences;
/// map/set order is irrelevant. Standard tags use their canonical meaning.
pub impl Eq for Value with fn equal(self, other) {
  match (self, other) {
    (Nil, Nil) => true
    (Bool(a), Bool(b)) => a == b
    (Text(a), Text(b)) => a == b
    (Character(a), Character(b)) => a == b
    (Symbol(a), Symbol(b)) | (Keyword(a), Keyword(b)) => a == b
    (Integer(a), Integer(b)) => a == b
    (BigInteger(a), BigInteger(b)) =>
      value_number_key(a, "N") == value_number_key(b, "N")
    (Decimal(a), Decimal(b)) =>
      value_number_key(a, "M") == value_number_key(b, "M")
    (Float(a), Float(b)) => a == b
    (List(a), List(b))
    | (List(a), Vector(b))
    | (Vector(a), List(b))
    | (Vector(a), Vector(b)) => value_sequence_equal(a, b)
    (Set(a), Set(b)) => {
      if a.length() != b.length() {
        return false
      }
      // Match once even for manually constructed arrays containing duplicates.
      let used = Array::make(b.length(), false)
      for x in a {
        let mut found = false
        for i = 0; i < b.length(); i = i + 1 {
          if !used[i] && x == b[i] {
            used[i] = true
            found = true
            break
          }
        }
        if !found {
          return false
        }
      }
      true
    }
    (Map(a), Map(b)) => {
      if a.length() != b.length() {
        return false
      }
      let used = Array::make(b.length(), false)
      for entry in a {
        let mut found = false
        for i = 0; i < b.length(); i = i + 1 {
          if !used[i] && entry.0 == b[i].0 && entry.1 == b[i].1 {
            used[i] = true
            found = true
            break
          }
        }
        if !found {
          return false
        }
      }
      true
    }
    (Tagged(tag_a, a), Tagged(tag_b, b)) => {
      if tag_a != tag_b {
        return false
      }
      match (tag_equality_key(tag_a, a), tag_equality_key(tag_b, b)) {
        (Some(x), Some(y)) => x == y
        _ => a == b
      }
    }
    _ => false
  }
}

///|
/// Hashes agree with EDN equality, including unordered maps/sets.
pub impl Hash for Value with fn hash_combine(self, hasher) {
  match self {
    Nil => hasher.combine_int(0)
    Bool(x) => {
      hasher.combine_int(1)
      hasher.combine(x)
    }
    Text(x) => {
      hasher.combine_int(2)
      hasher.combine(x)
    }
    Character(x) => {
      hasher.combine_int(3)
      hasher.combine(x)
    }
    Symbol(x) => {
      hasher.combine_int(4)
      hasher.combine(x)
    }
    Keyword(x) => {
      hasher.combine_int(5)
      hasher.combine(x)
    }
    Integer(x) => {
      hasher.combine_int(6)
      hasher.combine(x)
    }
    BigInteger(x) => {
      hasher.combine_int(7)
      hasher.combine(value_number_key(x, "N"))
    }
    Float(x) => {
      hasher.combine_int(8)
      hasher.combine(x)
    }
    Decimal(x) => {
      hasher.combine_int(9)
      hasher.combine(value_number_key(x, "M"))
    }
    List(xs) | Vector(xs) => {
      hasher.combine_int(10)
      hasher.combine_int(xs.length())
      for x in xs {
        hasher.combine(x)
      }
    }
    Map(xs) => {
      hasher.combine_int(11)
      hasher.combine_int(xs.length())
      let mut unordered = 0
      for entry in xs {
        unordered = unordered + hash(entry)
      }
      hasher.combine_int(unordered)
    }
    Set(xs) => {
      hasher.combine_int(12)
      hasher.combine_int(xs.length())
      let mut unordered = 0
      for x in xs {
        unordered = unordered + hash(x)
      }
      hasher.combine_int(unordered)
    }
    Tagged(tag, x) => {
      hasher.combine_int(13)
      hasher.combine(tag)
      match tag_equality_key(tag, x) {
        Some(key) => hasher.combine(key)
        None => hasher.combine(x)
      }
    }
  }
}

///|
/// Look up an EDN map key using structural equality.
pub fn Value::get(self : Value, key : Value) -> Value? {
  match self {
    Map(entries) => {
      for entry in entries {
        if entry.0 == key {
          return Some(entry.1)
        }
      }
      None
    }
    _ => None
  }
}

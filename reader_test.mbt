///|
fn reader_expect_error(
  input : String,
  options? : @edn.ReadOptions,
) -> @edn.EdnError raise Failure {
  try @edn.read_one(input, options?) |> ignore catch {
    error => error
  } noraise {
    _ => fail("expected EDN reader rejection")
  }
}

///|
test "reader recognizes scalar values and preserves categories" {
  let values = @edn.read_all(
    "nil true false \"hello\" \\a :app/name app/name / -42 9007199254740993N 0.10000000000000000001M 1e2",
  )
  assert_true(values.length() == 12)
  assert_true(values[0] is @edn.Value::Nil)
  assert_true(values[1] is @edn.Value::Bool(true))
  assert_true(values[2] is @edn.Value::Bool(false))
  assert_true(values[3] is @edn.Value::Text("hello"))
  assert_true(values[4] is @edn.Value::Character('a'))
  assert_true(values[5] is @edn.Value::Keyword("app/name"))
  assert_true(values[6] is @edn.Value::Symbol("app/name"))
  assert_true(values[7] is @edn.Value::Symbol("/"))
  assert_true(values[8] is @edn.Value::Integer(-42L))
  assert_true(values[9] is @edn.Value::BigInteger("9007199254740993"))
  assert_true(values[10] is @edn.Value::Decimal(_))
  assert_true(values[11] is @edn.Value::Float(100.0))
}

///|
test "reader preserves list vector map set and nonstring keys" {
  let value = @edn.read_one("([1 2] {[3 4] :pair} #{:a :b})")
  guard value is @edn.Value::List(items) else { fail("expected list") }
  assert_true(items.length() == 3)
  assert_true(items[0] is @edn.Value::Vector(_))
  guard items[1] is @edn.Value::Map(entries) else { fail("expected map") }
  assert_true(entries[0].0 is @edn.Value::Vector(_))
  assert_true(entries[0].1 is @edn.Value::Keyword("pair"))
  assert_true(items[2] is @edn.Value::Set(_))
}

///|
test "reader accepts commas comments and Unicode whitespace" {
  let value = @edn.read_one("; before\r\n[1,,,; inside\n2\u30003]\r; after\n")
  assert_true(
    value ==
    @edn.Value::Vector([
      @edn.Value::Integer(1L),
      @edn.Value::Integer(2L),
      @edn.Value::Integer(3L),
    ]),
  )
}

///|
test "reader decodes every standard string escape and surrogate pairs" {
  let value = @edn.read_one("\"\\t\\r\\n\\b\\f\\\\\\\"\\u03bb\\uD83D\\uDE00\"")
  assert_true(value is @edn.Value::Text("\t\r\n\b\u000c\\\"\u03bb\u{1F600}"))
  assert_true(
    @edn.read_one("\"line one\nline two\"")
    is @edn.Value::Text("line one\nline two"),
  )
  assert_true(@edn.read_one("\"\u{1F600}\"") is @edn.Value::Text("\u{1F600}"))
}

///|
test "reader accepts named Unicode and delimiter character literals" {
  let cases : Array[(String, Char)] = [
    ("\\newline", '\n'),
    ("\\return", '\r'),
    ("\\space", ' '),
    ("\\tab", '\t'),
    ("\\u0008", '\b'),
    ("\\u000c", '\u000c'),
    ("\\u03bb", '\u03bb'),
    ("\\\u{1F600}", '\u{1F600}'),
    ("\\)", ')'),
    ("\\]", ']'),
    ("\\}", '}'),
    ("\\(", '('),
    ("\\[", '['),
    ("\\{", '{'),
    ("\\;", ';'),
    ("\\\"", '"'),
    ("\\\\", '\\'),
    ("\\,", ','),
  ]
  for pair in cases {
    assert_true(@edn.read_one(pair.0) == @edn.Value::Character(pair.1))
  }
}

///|
test "Clojure-only named control characters are rejected" {
  ignore(reader_expect_error("\\backspace"))
  ignore(reader_expect_error("\\formfeed"))
}

///|
test "successive reader reaches stable EOF and read_all accepts empty input" {
  let reader = @edn.Reader::new("nil ; comment\n [1] #_2 :done")
  assert_true(reader.next() is Some(@edn.Value::Nil))
  assert_true(reader.next() is Some(@edn.Value::Vector(_)))
  assert_true(reader.next() is Some(@edn.Value::Keyword("done")))
  assert_true(reader.next() is None)
  assert_true(reader.next() is None)
  assert_true(@edn.read_all("").is_empty())
  assert_true(@edn.read_all("; comment\n#_ [1 2]").is_empty())
}

///|
test "read_one rejects empty input extra forms and malformed trailing input" {
  for input in ["", "; comment", "1 2", "1 ]", "1 #_", "1 #_[2", "#_1"] {
    ignore(reader_expect_error(input))
  }
  assert_true(@edn.read_one("1 #_2 ; end") is @edn.Value::Integer(1L))
}

///|
test "discards compose inside collections and tagged payloads" {
  assert_true(
    @edn.read_one("[#_1 2 #_ #_ 3 4 5]") ==
    @edn.Value::Vector([@edn.Value::Integer(2L), @edn.Value::Integer(5L)]),
  )
  assert_true(@edn.read_all("#_ #_ 1 2").is_empty())
  assert_true(@edn.read_one("#_tag 2") is @edn.Value::Integer(2L))
  assert_true(@edn.read_one("[#_ [#_1 2]]") == @edn.Value::Vector([]))
  assert_true(
    @edn.read_one("#app/item #_1 2") ==
    @edn.Value::Tagged("app/item", @edn.Value::Integer(2L)),
  )
  for input in ["#_", "[#_]", "[#_ #_ 1]", "#app/item #_1"] {
    ignore(reader_expect_error(input))
  }
}

///|
test "reader rejects mismatched unterminated and odd collections" {
  for input in ["(", "[", "{", "#{", "[1)", "(1]", "{1}", "{:a 1 :b}", "]"] {
    ignore(reader_expect_error(input))
  }
}

///|
test "reader rejects duplicates using EDN structural equality" {
  for
    input in [
      "{:a 1 :a 2}", "{[1 2] :a (1 2) :b}", "#{[1 2] (1 2)}", "#{#{1 2} #{2 1}}",
      "#{{:a 1 :b 2} {:b 2 :a 1}}", "#{1.0M 1.00M}", "#{1N +1N}",
    ] {
    ignore(reader_expect_error(input))
  }
  guard @edn.read_one("#{1 1N 1.0 1M}") is @edn.Value::Set(values) else {
    fail("expected category-preserving set")
  }
  assert_true(values.length() == 4)
}

///|
test "reader rejects malformed escapes and unpaired surrogate escapes" {
  for
    input in [
      "\"", "\"unterminated", "\"\\", "\"\\q\"", "\"\\u12\"", "\"\\u12xz\"", "\"\\uD800\"",
      "\"\\uDC00\"", "\"\\uD800x\"", "\"\\uD800\\n\"", "\"\\uD800\\u0041\"", "\\",
      "\\unknown", "\\u12", "\\u12xz", "\\uD800", "\\ ", "\\\n", "\\\t", "\\\u3000",
    ] {
    ignore(reader_expect_error(input))
  }
}

///|
test "reader rejects unsupported Clojure reader extensions" {
  for
    input in [
      "'name", "`name", "~name", "@name", "^:meta value", "#=(run)", "#\"regex\"",
      "#(inc %)", "#? (:clj 1)", "#:ns{:a 1}", "##NaN", "#nil 1", "#_1 #", "#_1 #/ 2",
    ] {
    ignore(reader_expect_error(input))
  }
}

///|
test "reader preserves custom tags and validates standard tags" {
  assert_true(
    @edn.read_one("#app/item {:id 1}") is @edn.Value::Tagged("app/item", _),
  )
  assert_true(
    @edn.read_one("#inst \"2024-02-29T12:34:56Z\"")
    is @edn.Value::Tagged("inst", _),
  )
  assert_true(
    @edn.read_one("#uuid \"550e8400-e29b-41d4-a716-446655440000\"")
    is @edn.Value::Tagged("uuid", _),
  )
  for
    input in [
      "#app/item", "#inst 1", "#inst \"2023-02-29T00:00:00Z\"", "#uuid \"not-a-uuid\"",
      "#uuid nil", "#1tag 2",
    ] {
    ignore(reader_expect_error(input))
  }
}

///|
test "reader can reject custom tags while allowing standard tags" {
  let options = { ..@edn.ReadOptions::default(), reject_unknown_tags: true, }
  ignore(reader_expect_error("#app/item 1", options~))
  ignore(reader_expect_error("#_#app/item 1 2", options~))
  assert_true(
    @edn.read_one("#uuid \"550e8400-e29b-41d4-a716-446655440000\"", options~)
    is @edn.Value::Tagged("uuid", _),
  )
}

///|
test "reader locations use UTF16 offsets and one-based CRLF coordinates" {
  let error = reader_expect_error("\"\u{1F600}\"\r\n]")
  guard error is @edn.EdnError::ParseError(_, location) else {
    fail("expected source-located error")
  }
  assert_true(location == { offset: 6, line: 2, column: 1, })
  let error = reader_expect_error("\"\u{1F600}\" ]")
  guard error is @edn.EdnError::ParseError(_, location) else {
    fail("expected source-located error")
  }
  assert_true(location == { offset: 5, line: 1, column: 6, })
}

///|
test "reader applies UTF16 input and token length limits" {
  ignore(
    reader_expect_error("\"\u{1F600}\"", options={
      ..@edn.ReadOptions::default(),
      max_input_length: 3,
    }),
  )
  ignore(
    reader_expect_error("\"\u{1F600}\"", options={
      ..@edn.ReadOptions::default(),
      max_token_length: 3,
    }),
  )
  assert_true(
    @edn.read_one("\"\u{1F600}\"", options={
      ..@edn.ReadOptions::default(),
      max_token_length: 4,
    })
    is @edn.Value::Text(_),
  )
  ignore(
    reader_expect_error("#app/item 1", options={
      ..@edn.ReadOptions::default(),
      max_token_length: 3,
    }),
  )
}

///|
test "reader depth limits include tags and nested discards" {
  let options = { ..@edn.ReadOptions::default(), max_depth: 1, }
  assert_true(@edn.read_one("[1]", options~) is @edn.Value::Vector(_))
  assert_true(
    @edn.read_one("#app/item 1", options~) is @edn.Value::Tagged(_, _),
  )
  for input in ["[[]]", "[#_1]", "#app/item []", "#_ #_ 1 2"] {
    ignore(reader_expect_error(input, options~))
  }
  assert_true(
    @edn.read_one("1", options={ ..@edn.ReadOptions::default(), max_depth: 0, })
    is @edn.Value::Integer(1L),
  )
}

///|
test "reader form budgets include nested and discarded values" {
  let options = { ..@edn.ReadOptions::default(), max_forms: 3, }
  assert_true(@edn.read_one("[1 2]", options~) is @edn.Value::Vector(_))
  ignore(reader_expect_error("[1 2 3]", options~))
  ignore(reader_expect_error("#_ [1 2] 3", options~))
  ignore(reader_expect_error("1 #_2 #_3", options~))
  ignore(
    reader_expect_error("nil", options={
      ..@edn.ReadOptions::default(),
      max_forms: 0,
    }),
  )
}

///|
test "reader rejects invalid resource options before parsing" {
  for
    options in [
      { ..@edn.ReadOptions::default(), max_depth: -1, },
      { ..@edn.ReadOptions::default(), max_forms: -1, },
      { ..@edn.ReadOptions::default(), max_input_length: -1, },
      { ..@edn.ReadOptions::default(), max_token_length: -1, },
    ] {
    ignore(reader_expect_error("nil", options~))
  }
}

///|
test "dispatch characters remain symbol constituents away from token start" {
  assert_true(@edn.read_one("name#_part") is @edn.Value::Symbol("name#_part"))
  let values = @edn.read_all("name#{}")
  assert_true(values.length() == 2)
  assert_true(values[0] is @edn.Value::Symbol("name#"))
  assert_true(values[1] is @edn.Value::Map(_))
  ignore(reader_expect_error("1#_2"))
}

///|
test "reader rejects invalid UTF16 in values comments and discarded text" {
  for code in [0xD800, 0xDC00] {
    let invalid = String::make(1, code.unsafe_to_char())
    for
      input in [
        invalid,
        "\"" + invalid + "\"",
        "1 ;" + invalid,
        "1 #_\"" + invalid + "\"",
      ] {
      ignore(reader_expect_error(input))
    }
  }
}

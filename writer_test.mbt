///|
fn writer_expect_error(value : @edn.Value) -> Unit raise {
  try @edn.write(value) catch {
    @edn.EdnError::WriteError(_) => ()
    _ => fail("expected a writer validation error")
  } noraise {
    encoded => fail("expected writer rejection, produced " + encoded)
  }
}

///|
test "writer preserves scalar categories and numeric precision" {
  assert_eq(@edn.write(@edn.Value::Nil), "nil")
  assert_eq(@edn.write(@edn.Value::Bool(true)), "true")
  assert_eq(@edn.write(@edn.Value::Bool(false)), "false")
  assert_eq(@edn.write(@edn.Value::Symbol("app/name")), "app/name")
  assert_eq(@edn.write(@edn.Value::Keyword("app/name")), ":app/name")
  assert_eq(
    @edn.write(@edn.Value::Integer(-9223372036854775808L)),
    "-9223372036854775808",
  )
  assert_eq(
    @edn.write(@edn.Value::BigInteger("+12345678901234567890")),
    "12345678901234567890N",
  )
  assert_eq(@edn.write(@edn.Value::Decimal("1.2300")), "123e-2M")
  assert_eq(@edn.write(@edn.Value::Float(2.0)), "2.0")
  assert_eq(@edn.write(@edn.Value::Float(-0.0)), "-0.0")
}

///|
test "writer escapes EDN strings without losing Unicode" {
  assert_eq(
    @edn.write(
      @edn.Value::Text("\"\\\n\r\t\u{8}\u{c}\u{0}\u{1f}中文\u{1f600}"),
    ),
    "\"\\\"\\\\\\n\\r\\t\\b\\f\\u0000\\u001f中文\u{1f600}\"",
  )
  assert_eq(@edn.write(@edn.Value::Text("")), "\"\"")
}

///|
test "writer emits standard named and Unicode characters" {
  let characters : Array[(Char, String)] = [
    (' ', "\\space"),
    ('\n', "\\newline"),
    ('\r', "\\return"),
    ('\t', "\\tab"),
    ('\u{8}', "\\u0008"),
    ('\u{c}', "\\u000c"),
    ('\u{0}', "\\u0000"),
    ('\u{7f}', "\\u007f"),
    (';', "\\;"),
    ('"', "\\\""),
    ('\\', "\\\\"),
    ('中', "\\中"),
    ('\u{1f600}', "\\\u{1f600}"),
  ]
  for (character, expected) in characters {
    assert_eq(@edn.write(@edn.Value::Character(character)), expected)
    assert_true(@edn.read_one(expected) == @edn.Value::Character(character))
  }
}

///|
test "writer deterministically sorts maps and sets without changing arrays" {
  let entries : Array[(@edn.Value, @edn.Value)] = [
    (@edn.Value::Keyword("z"), @edn.Value::Integer(2L)),
    (@edn.Value::Keyword("a"), @edn.Value::Integer(1L)),
  ]
  assert_eq(@edn.write(@edn.Value::Map(entries)), "{:a 1 :z 2}")
  assert_true(entries[0].0 == @edn.Value::Keyword("z"))
  let elements : Array[@edn.Value] = [
    @edn.Value::Integer(3L),
    @edn.Value::Integer(1L),
    @edn.Value::Integer(2L),
  ]
  assert_eq(@edn.write(@edn.Value::Set(elements)), "#{1 2 3}")
  assert_true(elements[0] == @edn.Value::Integer(3L))
  assert_eq(@edn.write(@edn.Value::List([])), "()")
  assert_eq(@edn.write(@edn.Value::Vector([])), "[]")
  assert_eq(@edn.write(@edn.Value::Map([])), "{}")
  assert_eq(@edn.write(@edn.Value::Set([])), "#{}")
}

///|
test "writer retains list and vector syntax in nested keys" {
  assert_eq(
    @edn.write(
      @edn.Value::Map([
        (
          @edn.Value::Vector([@edn.Value::Integer(2L)]),
          @edn.Value::Set([@edn.Value::Text("b"), @edn.Value::Text("a")]),
        ),
        (@edn.Value::List([@edn.Value::Integer(1L)]), @edn.Value::Nil),
      ]),
    ),
    "{(1) nil [2] #{\"a\" \"b\"}}",
  )
}

///|
test "writer rejects duplicate keys and equivalent sequence elements" {
  writer_expect_error(
    @edn.Value::Map([
      (@edn.Value::Keyword("a"), @edn.Value::Nil),
      (@edn.Value::Keyword("a"), @edn.Value::Bool(true)),
    ]),
  )
  writer_expect_error(
    @edn.Value::Set([@edn.Value::Integer(1L), @edn.Value::Integer(1L)]),
  )
  writer_expect_error(
    @edn.Value::Set([
      @edn.Value::List([@edn.Value::Integer(1L)]),
      @edn.Value::Vector([@edn.Value::Integer(1L)]),
    ]),
  )
  writer_expect_error(
    @edn.Value::Map([
      (
        @edn.Value::Map([
          (@edn.Value::Keyword("a"), @edn.Value::Nil),
          (@edn.Value::Keyword("b"), @edn.Value::Nil),
        ]),
        @edn.Value::Nil,
      ),
      (
        @edn.Value::Map([
          (@edn.Value::Keyword("b"), @edn.Value::Nil),
          (@edn.Value::Keyword("a"), @edn.Value::Nil),
        ]),
        @edn.Value::Nil,
      ),
    ]),
  )
  writer_expect_error(
    @edn.Value::Set([@edn.Value::BigInteger("+1"), @edn.Value::BigInteger("1")]),
  )
  writer_expect_error(
    @edn.Value::Set([@edn.Value::Decimal("1.0"), @edn.Value::Decimal("1.00")]),
  )
}

///|
test "writer rejects malformed manually constructed atoms" {
  for
    value in [
      @edn.Value::Symbol("nil"),
      @edn.Value::Symbol("true"),
      @edn.Value::Symbol("123"),
      @edn.Value::Symbol("a b"),
      @edn.Value::Symbol("bad/name/again"),
      @edn.Value::Keyword(""),
      @edn.Value::Keyword(":auto"),
      @edn.Value::BigInteger("1.5"),
      @edn.Value::BigInteger("1N"),
      @edn.Value::Decimal("oops"),
      @edn.Value::Decimal("1M"),
    ] {
    writer_expect_error(value)
  }
  writer_expect_error(@edn.Value::Float(0.0 / 0.0))
  writer_expect_error(@edn.Value::Float(1.0 / 0.0))
  writer_expect_error(@edn.Value::Float(-1.0 / 0.0))
}

///|
test "writer validates standard and unknown tags" {
  assert_eq(
    @edn.write(
      @edn.Value::Tagged(
        "app/item",
        @edn.Value::Vector([@edn.Value::Integer(1L)]),
      ),
    ),
    "#app/item [1]",
  )
  assert_eq(
    @edn.write(
      @edn.Value::Tagged(
        "uuid",
        @edn.Value::Text("550e8400-e29b-41d4-a716-446655440000"),
      ),
    ),
    "#uuid \"550e8400-e29b-41d4-a716-446655440000\"",
  )
  writer_expect_error(@edn.Value::Tagged("uuid", @edn.Value::Text("invalid")))
  writer_expect_error(@edn.Value::Tagged("inst", @edn.Value::Integer(1L)))
  writer_expect_error(@edn.Value::Tagged("bad tag", @edn.Value::Nil))
  writer_expect_error(@edn.Value::Tagged("nil", @edn.Value::Nil))
  writer_expect_error(@edn.Value::Tagged("+tag", @edn.Value::Nil))
}

///|
test "writer round trips all value categories" {
  let samples : Array[@edn.Value] = [
    @edn.Value::Nil,
    @edn.Value::Bool(false),
    @edn.Value::Text("Unicode 中文 \u{1f600} and \n newlines"),
    @edn.Value::Character('\u{1f600}'),
    @edn.Value::Symbol("app/thing"),
    @edn.Value::Keyword("app/thing"),
    @edn.Value::Integer(9223372036854775807L),
    @edn.Value::BigInteger("99999999999999999999999999999999999999"),
    @edn.Value::Float(0.1),
    @edn.Value::Float(1.0e100),
    @edn.Value::Decimal("123.456789012345678901234567890123456789"),
    @edn.Value::List([@edn.Value::Integer(1L), @edn.Value::Text("x")]),
    @edn.Value::Vector([@edn.Value::Integer(1L), @edn.Value::Text("x")]),
    @edn.Value::Map([
      (@edn.Value::Keyword("b"), @edn.Value::Nil),
      (@edn.Value::Keyword("a"), @edn.Value::Bool(true)),
    ]),
    @edn.Value::Set([@edn.Value::Keyword("b"), @edn.Value::Keyword("a")]),
    @edn.Value::Tagged(
      "app/thing",
      @edn.Value::Vector([@edn.Value::Integer(1L)]),
    ),
  ]
  for sample in samples {
    let encoded = @edn.write(sample)
    assert_true(@edn.read_one(encoded) == sample)
    assert_eq(@edn.write(@edn.read_one(encoded)), encoded)
  }
}

///|
test "writer enforces nesting node and output budgets" {
  let mut nested = @edn.Value::Nil
  for _ in 0..<130 {
    nested = @edn.Value::Vector([nested])
  }
  writer_expect_error(nested)
  writer_expect_error(@edn.Value::Vector(Array::make(100_000, @edn.Value::Nil)))
  writer_expect_error(@edn.Value::Text("x".repeat(8_388_609)))
}

///|
test "writer rejects cyclic caller owned arrays" {
  let items : Array[@edn.Value] = []
  let cyclic = @edn.Value::Vector(items)
  items.push(cyclic)
  writer_expect_error(cyclic)
}

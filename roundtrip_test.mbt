///|
priv struct FixtureRng {
  mut state : UInt32
}

///|
fn FixtureRng::next(self : FixtureRng, bound : Int32) -> Int32 {
  self.state = self.state * 1664525U + 1013904223U
  (self.state % bound.reinterpret_as_uint()).reinterpret_as_int()
}

///|
fn fixture_value(rng : FixtureRng, depth : Int32) -> @edn.Value {
  let kind = rng.next(if depth <= 0 { 11 } else { 16 })
  match kind {
    0 => Nil
    1 => Bool(rng.next(2) == 0)
    2 => Integer((rng.next(200000) - 100000).to_int64())
    3 => BigInteger("9007199254740993" + rng.next(1000).to_string())
    4 => Decimal("0.10000000000000000001")
    5 => Float(rng.next(100000).to_double() / 8.0)
    6 =>
      Text(
        "quotes \" slash \\ newline\n Chinese 中文 \u{1f642}" +
        rng.next(10).to_string(),
      )
    7 => Character(['a', '\n', '\\', '中', '\u{1f642}'][rng.next(5)])
    8 => Symbol("app/s" + rng.next(100).to_string())
    9 => Keyword("app/k" + rng.next(100).to_string())
    10 => Tagged("app/data", Text("original"))
    11 => {
      let values : Array[@edn.Value] = []
      for _ in 0..<rng.next(5) {
        values.push(fixture_value(rng, depth - 1))
      }
      List(values)
    }
    12 => {
      let values : Array[@edn.Value] = []
      for _ in 0..<rng.next(5) {
        values.push(fixture_value(rng, depth - 1))
      }
      Vector(values)
    }
    13 => {
      let entries : Array[(@edn.Value, @edn.Value)] = []
      for i in 0..<rng.next(5) {
        entries.push(
          (Vector([Integer(i.to_int64())]), fixture_value(rng, depth - 1)),
        )
      }
      Map(entries)
    }
    14 =>
      Set([Keyword("alpha"), Integer(rng.next(10).to_int64()), Text("distinct")])
    _ => Tagged("app/nested", fixture_value(rng, depth - 1))
  }
}

///|
test "512 fixed-seed generated typed round trips and writer stability" {
  let rng : FixtureRng = { state: 0xED020026U, }
  for _ in 0..<512 {
    let value = fixture_value(rng, 4)
    let text = @edn.write(value)
    let decoded = @edn.read_one(text)
    assert_true(decoded == value)
    assert_true(hash(decoded) == hash(value))
    assert_eq(@edn.write(decoded), text)
  }
}

///|
test "non-JSON types and exact values survive a deps-style document" {
  let input = "{:deps {org.clojure/clojure {:mvn/version \"1.12.0\"}} [1 2] #{3 4} :large 9007199254740993N :amount 0.10000000000000000001M}"
  let value = @edn.read_one(input)
  assert_true(
    value.get(Vector([Integer(1L), Integer(2L)])) ==
    Some(Set([Integer(3L), Integer(4L)])),
  )
  assert_true(
    value.get(Keyword("large")) == Some(BigInteger("9007199254740993")),
  )
  assert_true(
    value.get(Keyword("amount")) == Some(Decimal("10000000000000000001e-20")),
  )
  assert_true(@edn.read_one(@edn.write(value)) == value)
}

///|
test "known tag equivalent values reject duplicate collection keys" {
  for
    input in [
      "#{#uuid \"550E8400-E29B-41D4-A716-446655440000\" #uuid \"550e8400-e29b-41d4-a716-446655440000\"}",
      "{#inst \"2026-01-01T00:00:00Z\" 1 #inst \"2026-01-01T08:00:00.000+08:00\" 2}",
    ] {
    try {
      ignore(@edn.read_one(input))
      fail("duplicate semantic keys were accepted")
    } catch {
      @edn.EdnError::ParseError(_, _) => ()
      other => raise other
    }
  }
}

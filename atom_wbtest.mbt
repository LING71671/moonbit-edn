///|
test "all scalar and numeric categories" {
  assert_true(atom_value("nil") == Ok(Nil))
  assert_true(atom_value("false") == Ok(Bool(false)))
  assert_true(atom_value("+42") == Ok(Integer(42L)))
  assert_true(
    atom_value("-9223372036854775808") == Ok(Integer(-9223372036854775808L)),
  )
  assert_true(
    atom_value("9223372036854775807") == Ok(Integer(9223372036854775807L)),
  )
  assert_true(
    atom_value("9007199254740993N") == Ok(BigInteger("9007199254740993")),
  )
  assert_true(atom_value("-0N") == Ok(BigInteger("0")))
  assert_true(atom_value("1.25") == Ok(Float(1.25)))
  assert_true(
    atom_value("0.10000000000000000001M") ==
    Ok(Decimal("10000000000000000001e-20")),
  )
  assert_true(atom_value("1.2300e2M") == Ok(Decimal("123e0")))
  assert_true(atom_value("-0.00e20M") == Ok(Decimal("0e0")))
}

///|
test "invalid numbers and names are rejected" {
  for
    token in [
      "01", "-01N", "01M", "1.", "1e", "1e+", "1/2", "16rff", "9223372036854775808",
      "-9223372036854775809", "1.2N", "1e2N", "1e9999", "1e1000001M", "0.1e-1000000M",
      ":", "::foo", ":/", ":/a", "a/", "/a", "a/b/c", "foo/1bar", ".5", "foo/.1",
      "#=", "'quoted", "@deref",
    ] {
    assert_true(atom_value(token) is Err(_), msg=token)
  }
}

///|
test "symbol and keyword namespace grammar" {
  for
    token in [
      "foo", "foo/bar", "-", "+", ".", "/", "a#b", "a:b", "中文/名字", "a!?",
    ] {
    assert_true(atom_value(token) is Ok(Symbol(_)), msg=token)
    if token != "/" {
      assert_true(atom_value(":" + token) is Ok(Keyword(_)), msg=token)
    }
  }
}

///|
test "EDN equality and hashing retain numeric precision categories" {
  let pairs : Array[(Value, Value)] = [
    (BigInteger("+1"), BigInteger("1")),
    (Decimal("1.00"), Decimal("1e0")),
    (Decimal("0.00"), Decimal("-0e20")),
    (List([Integer(1L)]), Vector([Integer(1L)])),
    (Set([Integer(1L), Text("x")]), Set([Text("x"), Integer(1L)])),
    (
      Map([(Keyword("x"), Integer(1L)), (Vector([Integer(2L)]), Bool(true))]),
      Map([(List([Integer(2L)]), Bool(true)), (Keyword("x"), Integer(1L))]),
    ),
  ]
  for pair in pairs {
    assert_true(pair.0 == pair.1)
    assert_true(hash(pair.0) == hash(pair.1))
  }
  assert_true(Integer(1L) != BigInteger("1"))
  assert_true(Float(1.0) != Decimal("1"))
  assert_true(Integer(9007199254740993L) != Integer(9007199254740992L))
}

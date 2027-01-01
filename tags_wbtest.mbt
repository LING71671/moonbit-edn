///|
test "uuid accepts canonical groups with case-insensitive hexadecimal digits" {
  for
    uuid in [
      "00000000-0000-0000-0000-000000000000", "ffffffff-ffff-ffff-ffff-ffffffffffff",
      "A123b456-78Cd-90Ef-12Ab-34567890cDEF",
    ] {
    assert_eq(validate_tag("uuid", Text(uuid)), None)
  }
  assert_eq(
    tag_equality_key("uuid", Text("A123b456-78Cd-90Ef-12Ab-34567890cDEF")),
    Some("a123b456-78cd-90ef-12ab-34567890cdef"),
  )
}

///|
test "uuid rejects noncanonical groups nonhex and nonstring payloads" {
  for
    uuid in [
      "", "a123b45678cd90ef12ab34567890cdef", "a123b45-678cd-90ef-12ab-34567890cdef",
      "a123b456_78cd-90ef-12ab-34567890cdef", "g123b456-78cd-90ef-12ab-34567890cdef",
      "{a123b456-78cd-90ef-12ab-34567890cdef}", "a123b456-78cd-90ef-12ab-34567890cdeé",
    ] {
    assert_true(validate_tag("uuid", Text(uuid)) is Some(_))
    assert_eq(tag_equality_key("uuid", Text(uuid)), None)
  }
  assert_true(validate_tag("uuid", Nil) is Some(_))
}

///|
test "inst accepts Gregorian boundaries offsets and exact fractions" {
  for
    timestamp in [
      "0000-02-29T00:00:00Z", "9999-12-31T23:59:59.999999999999999999Z", "2000-02-29T12:34:56Z",
      "1900-02-28T00:00:00+23:59", "2026-11-02t00:00:00z", "2026-11-02T00:00:00-00:00",
      "2026-11-02T00:00:00.0+00:00", "0000-01-01T00:00:00+23:59",
    ] {
    assert_eq(validate_tag("inst", Text(timestamp)), None)
  }
}

///|
test "inst rejects malformed syntax impossible calendar and out of range fields" {
  for
    timestamp in [
      "", "2026", "2026-11-02", "2026-11-02 00:00:00Z", "2026-11-02T00:00Z", "2026-11-02T00:00:00",
      "2026-11-02T00:00:00.Z", "2026-11-02T00:00:00.1", "2026-11-02T00:00:00Zjunk",
      "2026-11-02T00:00:00+0000", "2026-11-02T00:00:00+00:00:00", "2026-11-02T00:00:00+24:00",
      "2026-11-02T00:00:00-00:60", "2026-11-02T24:00:00Z", "2026-11-02T23:60:00Z",
      "2026-11-02T23:59:61Z", "2026-00-02T00:00:00Z", "2026-13-02T00:00:00Z", "2026-11-00T00:00:00Z",
      "2026-11-31T00:00:00Z", "2026-04-31T00:00:00Z", "2026-02-29T00:00:00Z", "1900-02-29T00:00:00Z",
      "2026-1-02T00:00:00Z", "2026-11-2T00:00:00Z", "２０２６-11-02T00:00:00Z",
      "2026-11-02T00:00:00,1Z",
    ] {
    assert_true(validate_tag("inst", Text(timestamp)) is Some(_))
    assert_eq(tag_equality_key("inst", Text(timestamp)), None)
  }
  assert_true(validate_tag("inst", Vector([])) is Some(_))
}

///|
test "inst equality normalizes offsets dates and fractional trailing zeroes" {
  for
    (left, right) in [
      ("2026-11-02T00:00:00Z", "2026-11-02T08:00:00+08:00"),
      ("2026-01-01T00:00:00Z", "2025-12-31T19:00:00-05:00"),
      ("2000-03-01T00:00:00Z", "2000-02-29T23:00:00-01:00"),
      ("2026-11-02T00:00:00.123456789Z", "2026-11-02t00:00:00.123456789000z"),
      ("0000-01-01T00:00:00Z", "0000-01-01T00:00:00.000-00:00"),
    ] {
    assert_eq(
      tag_equality_key("inst", Text(left)),
      tag_equality_key("inst", Text(right)),
    )
  }
  assert_true(
    tag_equality_key("inst", Text("2026-11-02T00:00:00.123456789Z")) !=
    tag_equality_key("inst", Text("2026-11-02T00:00:00.123456788Z")),
  )
  assert_true(
    tag_equality_key("inst", Text("0000-01-01T00:00:00Z")) !=
    tag_equality_key("inst", Text("9999-12-31T23:59:59Z")),
  )
}

///|
test "inst validates announced leap seconds at their UTC minute" {
  for
    timestamp in [
      "1972-06-30T23:59:60Z", "1990-12-31T23:59:60Z", "2016-12-31T23:59:60.5Z", "2017-01-01T08:59:60+09:00",
      "2016-12-31T15:59:60-08:00",
    ] {
    assert_eq(validate_tag("inst", Text(timestamp)), None)
  }
  for
    timestamp in [
      "1972-06-30T22:59:60Z", "2016-12-30T23:59:60Z", "2016-12-31T23:59:60+01:00",
      "2026-12-31T23:59:60Z", "1971-12-31T23:59:60Z", "2017-01-01T00:00:60Z",
    ] {
    assert_true(validate_tag("inst", Text(timestamp)) is Some(_))
  }
  assert_eq(
    tag_equality_key("inst", Text("2016-12-31T23:59:60.50Z")),
    tag_equality_key("inst", Text("2017-01-01T08:59:60.5+09:00")),
  )
  assert_true(
    tag_equality_key("inst", Text("2016-12-31T23:59:60Z")) !=
    tag_equality_key("inst", Text("2017-01-01T00:00:00Z")),
  )
}

///|
test "unknown tags remain caller policy and keep no built in equality key" {
  assert_eq(validate_tag("app/custom", Vector([Nil])), None)
  assert_eq(tag_equality_key("app/custom", Vector([Nil])), None)
  assert_eq(validate_tag("INST", Text("invalid")), None)
}

///|
test "standard tag Value equality and hashing use canonical meanings" {
  for
    (left, right) in [
      (
        Tagged("uuid", Text("A123B456-78CD-90EF-12AB-34567890CDEF")),
        Tagged("uuid", Text("a123b456-78cd-90ef-12ab-34567890cdef")),
      ),
      (
        Tagged("inst", Text("2000-03-01T00:00:00.123456789Z")),
        Tagged("inst", Text("2000-02-29T19:00:00.1234567890-05:00")),
      ),
      (
        Tagged("inst", Text("2016-12-31T23:59:60Z")),
        Tagged("inst", Text("2017-01-01T08:59:60.000+09:00")),
      ),
    ] {
    assert_eq(left, right)
    assert_eq(hash(left), hash(right))
    assert_eq(Map([(left, Text("found"))]).get(right), Some(Text("found")))
  }
  let invalid = Tagged("inst", Text("invalid"))
  assert_eq(invalid, invalid)
  assert_eq(hash(invalid), hash(invalid))
  assert_true(Tagged("app/left", Nil) != Tagged("app/right", Nil))
}

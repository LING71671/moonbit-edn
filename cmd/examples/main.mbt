///|
fn main {
  try {
    let deps = @edn.read_one(
      "{:deps {org.clojure/clojure {:mvn/version \"1.12.0\"}} :paths [\"src\"]}",
    )
    match deps.get(Keyword("deps")) {
      Some(Map(entries)) =>
        for (library, options) in entries {
          match options.get(Keyword("mvn/version")) {
            Some(Text(version)) =>
              println("dependency: " + @edn.write(library) + " " + version)
            _ => ()
          }
        }
      _ => ()
    }
    println("deps: " + @edn.write(deps))

    let transaction : @edn.Value = Vector([
      Map([
        (Keyword("db/id"), Text("new-person")),
        (Keyword("person/name"), Text("Ada")),
        (
          Keyword("person/id"),
          Tagged("uuid", Text("550e8400-e29b-41d4-a716-446655440000")),
        ),
        (Keyword("person/balance"), Decimal("0.10000000000000000001")),
      ]),
    ])
    let tx_text = @edn.write(transaction)
    if @edn.read_one(tx_text) != transaction {
      abort("transaction round trip failed")
    }
    println("transaction: " + tx_text)

    let reader = @edn.Reader::new(
      "{:record/id 9007199254740993N :amount 0.10000000000000000001M} #app/point [1 2] #{:a :b}",
    )
    let mut count = 0
    while reader.next() is Some(value) {
      let encoded = @edn.write(value)
      if @edn.read_one(encoded) != value {
        abort("record round trip failed")
      }
      println("record: " + encoded)
      count += 1
    }
    println("records processed: " + count.to_string())
  } catch {
    error => abort(error.to_string())
  }
}

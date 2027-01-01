///|
fn scalar(kind : String, text : String) -> Json {
  Json::array([Json::string(kind), Json::string(text)])
}

///|
fn normalized(value : @edn.Value) -> Json {
  match value {
    Nil => Json::array([Json::string("nil")])
    Bool(value) => Json::array([Json::string("bool"), Json::boolean(value)])
    Text(value) => scalar("string", value)
    Character(value) => scalar("char", value.to_string())
    Symbol(value) => scalar("symbol", value)
    Keyword(value) => scalar("keyword", value)
    Integer(value) => scalar("integer", value.to_string())
    BigInteger(value) => scalar("integer", value)
    Float(value) => Json::array([Json::string("float"), Json::number(value)])
    Decimal(value) => scalar("decimal", value)
    List(values) =>
      Json::array([Json::string("list"), Json::array(values.map(normalized))])
    Vector(values) =>
      Json::array([Json::string("vector"), Json::array(values.map(normalized))])
    Set(values) =>
      Json::array([Json::string("set"), Json::array(values.map(normalized))])
    Map(entries) =>
      Json::array([
        Json::string("map"),
        Json::array(
          entries.map(entry => {
            Json::array([normalized(entry.0), normalized(entry.1)])
          }),
        ),
      ])
    Tagged(tag, payload) =>
      Json::array([Json::string("tag"), Json::string(tag), normalized(payload)])
  }
}

///|
fn main {
  let mut started = false
  for input in @env.args() {
    if input == "--edn" {
      started = true
      continue
    }
    if !started {
      continue
    }
    try {
      let value = @edn.read_one(input)
      let record = Json::object({
        "input": Json::string(input),
        "output": Json::string(@edn.write(value)),
        "normalized": normalized(value),
      })
      println(record.stringify())
    } catch {
      error => abort(error.to_string())
    }
  }
}

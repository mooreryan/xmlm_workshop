import gleam/list
import gleam/string
import qcheck
import xmlm
import xmlm_workshop

pub fn input_text_content__test() {
  let input =
    xmlm.from_string("<a>   apple   <b>   pie </b>      is good   </a>")
  let assert Ok(#(xmlm.Dtd(_), input)) = xmlm.signal(input)
  let assert Ok(#(result, _)) = xmlm_workshop.input_text_content(input)
  assert result == "   apple      pie       is good   "
}

pub fn input_text_content_2__test() {
  let input = xmlm.from_string("<a>apple</a>")
  let assert Ok(#(xmlm.Dtd(_), input)) = xmlm.signal(input)
  let assert Ok(#(result, _)) = xmlm_workshop.input_text_content(input)
  assert result == "apple"
}

pub fn input_text_content_3__test() {
  let input = xmlm.from_string("<a></a>")
  let assert Ok(#(xmlm.Dtd(_), input)) = xmlm.signal(input)
  let assert Ok(#(result, _)) = xmlm_workshop.input_text_content(input)
  assert result == ""
}

pub fn input_text_content_4__test() {
  let input = xmlm.from_string("<a><b>banana</b></a>")
  let assert Ok(#(xmlm.Dtd(_), input)) = xmlm.signal(input)
  let assert Ok(#(result, _)) = xmlm_workshop.input_text_content(input)
  assert result == "banana"
}

pub fn input_text_content_5__test() {
  let input = xmlm.from_string("<a><b><c>cherry</c></b></a>")
  let assert Ok(#(xmlm.Dtd(_), input)) = xmlm.signal(input)
  let assert Ok(#(result, _)) = xmlm_workshop.input_text_content(input)
  assert result == "cherry"
}

const silly_xml: String = "<?xml version=\"1.0\"?>
<!DOCTYPE snack PUBLIC \"snack\" \"https://www.example.com/snack.dtd\">
<snack><a>Apple<b>Pie</b>Good</a><a>Yeah</a></snack>"

pub fn input_text_content_6__test() {
  let input = xmlm.from_string(silly_xml)
  let assert Ok(#(xmlm.Dtd(_), input)) = xmlm.signal(input)
  let assert Ok(#(text, _)) = xmlm_workshop.input_text_content(input)
  assert text == "ApplePieGoodYeah"

  let assert Ok(#(xmlm.ElementStart(_), input)) = xmlm.signal(input)
  let assert Ok(#(text, input2)) = xmlm_workshop.input_text_content(input)
  assert text == "ApplePieGood"

  let assert Ok(#(text, _)) = xmlm_workshop.input_text_content(input2)
  assert text == "Yeah"
}

/// This is a tedious walk through to make sure the the input_text_content
/// function works as expected at the start of every signal in a doc.
///
pub fn input_text_content__walking_through_signals__test() {
  let input = xmlm.from_string(silly_xml) |> xmlm.with_stripping(True)

  let assert Error(xmlm_workshop.UnexpectedSignal(_)) =
    xmlm_workshop.input_text_content(input)

  let assert Ok(#(xmlm.Dtd(_), input)) = xmlm.signal(input)

  // NOTE: We are ignoring the returned input, so that we can signal on the OLD
  // input and keep asserting that things are going how we think they should.
  let assert Ok(#(text, _)) = xmlm_workshop.input_text_content(input)
  assert text == "ApplePieGoodYeah"

  let assert Ok(#(xmlm.ElementStart(_), input)) = xmlm.signal(input)

  let assert Ok(#(text, _)) = xmlm_workshop.input_text_content(input)
  assert text == "ApplePieGood"

  let assert Ok(#(xmlm.ElementStart(_), input)) = xmlm.signal(input)

  let assert Ok(#(xmlm.Data("Apple"), input)) = xmlm.signal(input)

  let assert Ok(#(text, _)) = xmlm_workshop.input_text_content(input)
  assert text == "Pie"

  let assert Ok(#(
    xmlm.ElementStart(xmlm.Tag(
      name: xmlm.Name(uri: "", local: "b"),
      attributes: _,
    )),
    input,
  )) = xmlm.signal(input)

  let assert Ok(#(xmlm.Data("Pie"), input)) = xmlm.signal(input)

  let assert Ok(#(xmlm.ElementEnd, input)) = xmlm.signal(input)

  let assert Ok(#(xmlm.Data("Good"), input)) = xmlm.signal(input)

  let assert Ok(#(xmlm.ElementEnd, input)) = xmlm.signal(input)

  let assert Ok(#(text, _)) = xmlm_workshop.input_text_content(input)
  assert text == "Yeah"

  let assert Ok(#(xmlm.ElementStart(_), input)) = xmlm.signal(input)

  let assert Error(xmlm_workshop.UnexpectedSignal(_)) =
    xmlm_workshop.input_text_content(input)

  let assert Ok(#(xmlm.Data("Yeah"), input)) = xmlm.signal(input)

  let assert Error(xmlm_workshop.UnexpectedSignal(_)) =
    xmlm_workshop.input_text_content(input)

  let assert Ok(#(xmlm.ElementEnd, input)) = xmlm.signal(input)

  let assert Ok(#(xmlm.ElementEnd, input)) = xmlm.signal(input)

  let assert Error(xmlm_workshop.XmlmInputError(_)) =
    xmlm_workshop.input_text_content(input)
}

type Content {
  ContentText(String)
  ContentElement(Element)
}

fn content_to_string(content: Content) -> String {
  case content {
    ContentText(text) -> text
    ContentElement(element) -> element_to_string(element)
  }
}

type Element {
  Element(name: String, children: List(Content))
}

fn element_to_string(element: Element) {
  let start_tag = "<" <> element.name <> ">"

  let content = list.map(element.children, content_to_string) |> string.join("")

  let end_tag = "</" <> element.name <> ">"

  start_tag <> content <> end_tag
}

fn content_text_generator() {
  use text <- qcheck.map(qcheck.generic_string(
    codepoints_from: qcheck.alphanumeric_ascii_codepoint(),
    length_from: qcheck.bounded_int(from: 0, to: max_content_length),
  ))
  ContentText(text)
}

fn content_tag_generator(depth: Int) {
  use tag <- qcheck.map(tag_generator(depth - 1))
  ContentElement(tag)
}

fn content_generator(depth: Int) {
  case depth {
    0 -> content_text_generator()
    _ ->
      qcheck.from_generators(content_text_generator(), [
        content_tag_generator(depth),
      ])
  }
}

// TODO: could use a generator that has more codepoints but avoids XML
// "punctuation"
fn tag_name_generator() {
  qcheck.generic_string(
    codepoints_from: qcheck.alphabetic_ascii_codepoint(),
    length_from: qcheck.bounded_int(from: 1, to: max_tag_name_length),
  )
}

fn tag_generator(max_depth depth: Int) {
  use name <- qcheck.bind(tag_name_generator())
  use children <- qcheck.bind(qcheck.generic_list(
    elements_from: content_generator(depth),
    length_from: qcheck.bounded_int(from: 0, to: max_children_length),
  ))
  qcheck.return(Element(name:, children:))
}

/// Get the text content of all signals (to the end) in a given input.
///
fn input_text_content_oracle(input) {
  let assert Ok(#(signals, _input)) = xmlm.signals(input)

  signals
  |> list.filter_map(fn(signal) {
    case signal {
      xmlm.Data(content) -> Ok(content)
      _ -> Error(Nil)
    }
  })
  |> string.join("")
}

const max_tag_name_length: Int = 3

const max_content_length: Int = 10

const max_depth: Int = 4

/// Don't set this too high or the test will take a long time to run.
///
const max_children_length: Int = 5

// Note: generating the data for this test can get pretty slow if you set the
// const value above too high.
//
pub fn input_text_content_matches_oracle__test() {
  use tag <- qcheck.given(tag_generator(max_depth: max_depth))
  let tag_string = element_to_string(tag)
  let input = xmlm.from_string(tag_string)
  // XML docs with no DTD will signal Dtd(None) for the first input.
  let assert Ok(#(xmlm.Dtd(_), input)) = xmlm.signal(input)
  let expected = input_text_content_oracle(input)
  let assert Ok(#(actual, _input)) = xmlm_workshop.input_text_content(input)
  assert actual == expected
}

import gleam/list
import gleam/result
import gleam/string
import xmlm

/// Error type for this module. Ususually we may provide more granular error
/// reporting than xmlm itself.
///
pub type XmlmWorkshopError {
  /// Wrapped version of the original xmlm.InputError. This will be the error
  /// when we can't or don't give you any additional info.
  ///
  XmlmInputError(xmlm.InputError)

  /// Returned by functions that expecet a certain `xmlm.Name` to be present.
  ///
  UnexpectedName(String)

  /// Returned by functions that expecet a certain `xmlm.Signal` to be present.
  ///
  UnexpectedSignal(String)

  /// Returned by functions that do not expecet to see the end-of-input, but do.
  ///
  UnexpectedEoi
}

/// Use `eoi_guard` when you want to return an `UnexpectedEoi` error value if
/// you hit the end of input.
///
/// This can be useful in cases where you want to `peek`, `signal`, or skip to
/// an element, but you do _not_ expect to hit the EOI. For example, this could
/// indicate an element wasn't found, or stuff like that.
///
/// ## Example
///
/// ```gleam
/// use input <- eoi_guard(input)
/// case xmlm.signal(input) {
///   Error(e) -> Error(XmlmInputError(e))
///   Ok(x) -> Ok(x)
/// }
/// ```
///
/// Unlike their xmlm counterparts, the `signal` and `peek` functions in this
/// module already use this function!
///
pub fn eoi_guard(
  input: xmlm.Input,
  callback: fn(xmlm.Input) -> Result(a, XmlmWorkshopError),
) -> Result(a, XmlmWorkshopError) {
  case eoi(input) {
    Error(e) -> Error(e)
    Ok(#(True, _input)) -> Error(UnexpectedEoi)
    Ok(#(False, input)) -> callback(input)
  }
}

/// Like `xmlm.signal`, except that it guards against accidental EOI and returns
/// an `XmlmWorkshopError` instead of `xmlm.InputError`.
///
/// See [eoi_guard](#eoi_guard) for more info.
///
pub fn signal(
  input: xmlm.Input,
) -> Result(#(xmlm.Signal, xmlm.Input), XmlmWorkshopError) {
  use input <- eoi_guard(input)

  case xmlm.signal(input) {
    Ok(x) -> Ok(x)
    Error(error) -> Error(XmlmInputError(error))
  }
}

/// Like `xmlm.peek`, except that it guards against accidental EOI and returns
/// an `XmlmWorkshopError` instead of `xmlm.InputError`.
///
/// See [eoi_guard](#eoi_guard) for more info.
///
pub fn peek(
  input: xmlm.Input,
) -> Result(#(xmlm.Signal, xmlm.Input), XmlmWorkshopError) {
  use input <- eoi_guard(input)

  case xmlm.peek(input) {
    Ok(x) -> Ok(x)
    Error(error) -> Error(XmlmInputError(error))
  }
}

/// Like `xmlm.eoi`, except that it returns an `XmlmWorkshopError` instead of
/// `xmlm.InputError`.
///
fn eoi(input: xmlm.Input) -> Result(#(Bool, xmlm.Input), XmlmWorkshopError) {
  xmlm.eoi(input) |> result.map_error(XmlmInputError)
}

/// `accept_dtd(input)` advances the `input` past the current signal.
///
pub fn accept_any_signal(
  input: xmlm.Input,
) -> Result(xmlm.Input, XmlmWorkshopError) {
  case signal(input) {
    Ok(#(_signal, input)) -> Ok(input)
    Error(error) -> Error(error)
  }
}

/// `accept_dtd(input)` advances the `input` past the current signal if it is an
/// `Dtd` signal (regardless of it is has data or not). Else, an error is
/// returned.
///
pub fn accept_dtd(input: xmlm.Input) -> Result(xmlm.Input, XmlmWorkshopError) {
  case peek(input) {
    Error(error) -> Error(error)
    Ok(#(xmlm.Dtd(_), input)) -> accept_any_signal(input)
    Ok(#(xmlm.ElementStart(_), _input)) ->
      Error(UnexpectedSignal("expected: Dtd, got: ElementStart"))
    Ok(#(xmlm.ElementEnd, _input)) ->
      Error(UnexpectedSignal("expected: Dtd, got: ElementEnd"))
    Ok(#(xmlm.Data(_), _input)) ->
      Error(UnexpectedSignal("expected: Dtd, got: Data"))
  }
}

/// `accept_any_element_start(input)` advances the `input` past the current signal if
/// it is an `ElementStart` signal.  Else, an error is returned.
///
/// Use [accept_element_start](#accept_element_start) if you care about the
/// `Name`.
///
pub fn accept_any_element_start(input: xmlm.Input) {
  case peek(input) {
    Ok(#(xmlm.ElementStart(xmlm.Tag(name: _, attributes: _)), input)) ->
      accept_any_signal(input)
    Ok(#(signal, _input)) ->
      Error(UnexpectedSignal(
        "expected: ElementStart, got: " <> xmlm.signal_to_string(signal),
      ))
    Error(e) -> Error(e)
  }
}

/// `accept_element_start(input, named: name)` advances the `input` past the
/// current signal if it is an `ElementStart` signal whose `Tag` has the given
/// `Name`.
///
/// If the current signal is not an `ElementStart` or if it has the wrong
/// `Name`, an error is returned.
///
/// Use [accept_any_element_start](#accept_any_element_start) if you don't care
/// about the `Name`.
///
pub fn accept_element_start(
  input: xmlm.Input,
  named expected_name: xmlm.Name,
) -> Result(xmlm.Input, XmlmWorkshopError) {
  case peek(input) {
    Ok(#(xmlm.ElementStart(xmlm.Tag(name: name, attributes: _)), input))
      if name == expected_name
    -> accept_any_signal(input)
    Ok(#(xmlm.ElementStart(xmlm.Tag(name: name, attributes: _)), _input)) ->
      Error(UnexpectedName(
        "expected: "
        <> xmlm.name_to_string(expected_name)
        <> ", got: "
        <> xmlm.name_to_string(name),
      ))
    Ok(#(signal, _input)) ->
      Error(UnexpectedSignal(
        "expected: ElementStart, got: " <> xmlm.signal_to_string(signal),
      ))
    Error(e) -> Error(e)
  }
}

/// `skip_to_element_start(input, named: name)` advances the input to the first
/// `ElementStart` signal whose `Tag` has the given `Name`.
///
/// The returned `Input` will have the desired `ElementStart` such that the next
/// time `peek` or `signal` is called, the resulting signal will be that one.
///
/// This function guards against accidentally hitting EOI, which means you can
/// pattern match on UnexpectedEoi to see if your element does not exist in the
/// remainder of the `Input` (document).
///
pub fn skip_to_element_start(
  input: xmlm.Input,
  named expected_name: xmlm.Name,
) -> Result(xmlm.Input, XmlmWorkshopError) {
  case eoi(input) {
    Error(e) -> Error(e)

    // If we reach the end of input before hitting the target signal, let the
    // user know.
    Ok(#(True, _input)) -> Error(UnexpectedEoi)

    Ok(#(False, input)) -> {
      case peek(input) {
        Error(e) -> Error(e)

        // We found the ElementStart signal with the name we were looking for. We
        // _do not_ input this signal, rather, return the `Input` to the user so
        // that the next time they `peek` or `signal` it will be the ElementStart
        // signal that they were looking for.
        Ok(#(xmlm.ElementStart(xmlm.Tag(name: name, attributes: _)), input))
          if name == expected_name
        -> Ok(input)

        // We didn't find the ElementStart signal with the correct Name. So we need
        // to input this signal and try the next one.
        Ok(#(_, input)) -> {
          case signal(input) {
            Error(e) -> Error(e)
            Ok(#(_, input)) ->
              skip_to_element_start(input, named: expected_name)
          }
        }
      }
    }
  }
}

/// `accept_element_end(input)` advances the `input` past the current signal if
/// it is an `ElementEnd` signal.  Else, an error is returned.
///
pub fn accept_element_end(
  input: xmlm.Input,
) -> Result(xmlm.Input, XmlmWorkshopError) {
  case peek(input) {
    Error(error) -> Error(error)

    Ok(#(xmlm.Dtd(_), _input)) ->
      Error(UnexpectedSignal("expected: ElementEnd, got: Dtd"))

    Ok(#(xmlm.ElementStart(_), _input)) ->
      Error(UnexpectedSignal("expected: ElementEnd, got: ElementStart"))

    Ok(#(xmlm.ElementEnd, input)) -> accept_any_signal(input)

    Ok(#(xmlm.Data(_), _input)) ->
      Error(UnexpectedSignal("expected: ElementEnd, got: Data"))
  }
}

/// `accept_data(input)` advances the `input` past the current signal if
/// it is an `Data` signal.  Else, an error is returned.
///
pub fn accept_data(input: xmlm.Input) -> Result(xmlm.Input, XmlmWorkshopError) {
  case peek(input) {
    Error(error) -> Error(error)

    Ok(#(xmlm.Dtd(_), _input)) ->
      Error(UnexpectedSignal("expected: Data, got: Dtd"))

    Ok(#(xmlm.ElementStart(_), _input)) ->
      Error(UnexpectedSignal("expected: Data, got: ElementStart"))

    Ok(#(xmlm.ElementEnd, _input)) ->
      Error(UnexpectedSignal("expected: Data, got: ElementEnd"))

    Ok(#(xmlm.Data(_), input)) -> accept_any_signal(input)
  }
}

/// Input the text content of a node and its descendants.
///
/// By "node", I mean a well-formed sequence of signals starting on
/// `xmlm.ElementStart` and ending with `xmlm.ElementEnd`. This may also include
/// nested nodes.
///
pub fn input_text_content(
  input: xmlm.Input,
) -> Result(#(String, xmlm.Input), XmlmWorkshopError) {
  do_input_text_content(input, 0, [])
}

fn do_input_text_content(
  input: xmlm.Input,
  depth depth: Int,
  acc acc: List(String),
) -> Result(#(String, xmlm.Input), XmlmWorkshopError) {
  // We can signal here rather than peek, because if there is an error at some
  // point, the user can continue on with the `input` that was passed into this
  // function. Additionally, peek wouldn't speed this up as we would need to
  // actually input the signal for each branch other than the Error.
  //
  // We don't need to check for eoi here because the depth check will prevent us
  // from hitting the end of the document in a well-formed XML document.
  //
  case signal(input) {
    Error(error) -> Error(error)

    Ok(#(xmlm.Dtd(_), _input)) ->
      Error(UnexpectedSignal("expected: ElementStart, got: Dtd"))

    Ok(#(xmlm.ElementStart(_), input)) ->
      do_input_text_content(input, depth: depth + 1, acc:)

    Ok(#(xmlm.ElementEnd, input)) ->
      case depth {
        // If we are still at depth zero, it means we never saw an ElementStart
        // signal.
        0 -> Error(UnexpectedSignal("expected: ElementStart, got: ElementEnd"))
        1 -> {
          let data = acc |> list.reverse |> string.join("")
          Ok(#(data, input))
        }
        _ -> do_input_text_content(input, depth: depth - 1, acc:)
      }

    Ok(#(xmlm.Data(string), input)) ->
      case depth {
        // If we are still at depth zero, it means we never saw an ElementStart
        // signal.
        0 ->
          Error(UnexpectedSignal(
            "expected: ElementStart, got: Data(" <> string <> ")",
          ))
        _ -> do_input_text_content(input, depth:, acc: [string, ..acc])
      }
  }
}

/// Construct a `Name` with the given local name witout a namespace.
///
/// Convenience function for constructing names like this:
/// `xmlm.Name(uri: "", local: "wibble")`.
///
pub fn local_name(name: String) -> xmlm.Name {
  xmlm.Name(local: name, uri: "")
}

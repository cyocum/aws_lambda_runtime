module Make(H : Json_handler_intf.S) : Handler.S  =
struct
  type input = Yojson.Safe.t
  type output = Yojson.Safe.t

  let content_type = "application/json"
  let input_of_string s = Yojson.Safe.from_string s
  let string_of_output s = Yojson.Safe.to_string s
  let is_success = H.is_success
  let handle_request = H.handle_request        
end

module type S =
sig
  val handle_request : Context.t -> Yojson.Safe.t -> Yojson.Safe.t
  val is_success : Yojson.Safe.t -> bool
end



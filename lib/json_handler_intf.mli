module type S =
sig
  type t = Yojson.Safe.t
  val handle_request : Context.t -> t -> t
  val is_success : t -> bool
end



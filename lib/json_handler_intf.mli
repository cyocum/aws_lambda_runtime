module type S =
sig
  type t = Yojson.Safe.t
  val handle_request : Context.t -> t -> t
  val is_success : t -> bool
end

module Make(_ : S) :
  Handler.S with
  type input = Yojson.Safe.t and type output = Yojson.Safe.t



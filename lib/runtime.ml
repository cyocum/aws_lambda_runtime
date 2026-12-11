module type S =
sig
  val invoke_handler : unit -> unit
end

module Make(Handler : Handler.S) : S =
struct
  type t = {
    user_agent_header : string;
    next_invocation_endpoint : Uri.t;
    handler_result_endpoint : Uri.t;
  }

  exception AWSLambdaRuntimeApiMissing

  let build_lambda_runtime () =
    let endpoint_url =
      match Base.Sys.getenv "AWS_LAMBDA_RUNTIME_API" with
      | Some api_url -> Base.Printf.sprintf "http://%s/2018-06-01/runtime" api_url
      | None ->
        raise AWSLambdaRuntimeApiMissing
    in
    {
      user_agent_header = "AWS_Lambda_OCaml/0.3";
      next_invocation_endpoint = Uri.of_string (Base.Printf.sprintf "%s/invocation/next" endpoint_url);
      handler_result_endpoint = Uri.of_string (Base.Printf.sprintf "%s/invocation/" endpoint_url);
    }

  let request_next_invocation rt client runtime_sw =
    let headers = Http.Header.init_with "User-Agent" rt.user_agent_header in
    let resp, body = Cohttp_eio.Client.get client ~sw:runtime_sw ~headers rt.next_invocation_endpoint in 
    let raw_body = Eio.Buf_read.(parse_exn take_all ~max_size:Stdlib.max_int) body in
    (resp, raw_body)
    
  let report_invocation_outcome rt client outcome req_id runtime_sw =
    let path, payload, content_type =
      match outcome with
      | Ok handler_output ->
        let endpoint = 
          if Handler.is_success handler_output then
            "/response"
          else
            "/error"
        in
        (endpoint, Handler.string_of_output handler_output, Handler.content_type)
      | Error exn_msg ->
        let json_error =
          Yojson.Basic.to_string
            (`Assoc [
                ("errorMessage", `String exn_msg);
                ("errorType", `String "UnhandledException");
              ])
        in
        ("/error", json_error, "application/json")
    in
    let url = (Uri.of_string ((Uri.to_string rt.handler_result_endpoint) ^ (req_id) ^ path)) in
    let headers = Http.Header.of_list 
      [
        ("content-type", content_type);
        ("content-length", string_of_int (Base.String.length payload));
        ("User-Agent", rt.user_agent_header);
      ]
    in
    let response, _ =
      Cohttp_eio.Client.post ~sw:runtime_sw ~body:(Cohttp_eio.Body.of_string payload) ~headers client url 
    in
    match Cohttp.Response.status response with
    | `OK | `Accepted -> ()
    | status ->
      failwith (Printf.sprintf "Get reporting invocation outcome failed with status %s"
                    (Cohttp.Code.string_of_status status))
    
  let poll_loop runtime_sw client env rt =
    while true do 
      let response, body = request_next_invocation rt client runtime_sw in
      match Cohttp.Response.status response with
      | `OK | `Accepted -> 
        Eio.Switch.run (fun handler_sw -> 
            let context = Context.create_context (Http.Response.headers response) handler_sw env in
            let outcome =
              try 
                let handler_input = Handler.input_of_string body in
                let handler_output = Handler.handle_request context handler_input in
                Ok handler_output
              with
              | exn ->
                Error (Base.Exn.to_string exn)
            in
            report_invocation_outcome rt client outcome context.Context.request_id runtime_sw
          )
      | status ->
        failwith (Printf.sprintf "Get next invocation failed with status %s"
                    (Cohttp.Code.string_of_status status))
    done
  
  let invoke_handler () =
    let rt = build_lambda_runtime () in
    Eio_main.run (fun env ->
        Eio.Switch.run (fun runtime_sw ->
            let client = Cohttp_eio.Client.make ~https:None (Eio.Stdenv.net env) in
            poll_loop runtime_sw client env rt
          ))
end 

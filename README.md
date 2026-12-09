# AWS Lambda Runtime

This provides a library which will allow someone to write a AWS Lambda
handler. This utilises
[Cohttp](https://github.com/mirage/ocaml-cohttp) for http calls and
[Eio
](https://github.com/ocaml-multicore/eio) for concurrency.

Each handler is given it's own `Eio.Switch`, clock, and networking
environment so that the handler can make its own outbound calls to
other services if necessary (see
[Context](https://github.com/cyocum/aws_lambda_runtime/blob/cohttp_eio/lib/context.ml)
for what is avaliable).

The Lambda Runtime is deliberately small. It does not provide JSON
parsing. Although, it does use
[Yojson](https://github.com/ocaml-community/yojson) internally for
error handling and users are encouraged to use that or
[atdgen](https://github.com/mjambon/atdgen) for more complex cases.

# Compiling 

To compile the library, just use dune from the top level directory of
the project:

```
dune build
```

To install into opam locally, quickly:

```
opam install . --working-dir 
```

You can use `aws_lambda_runtime` library from your projects.

# Example Use 

This is, again very deliberately, a small handler that shows how to
use the library.

```
module Foo = struct
  type input = { foo : string }
  type output = { bar : string; is_success : bool; request : string }
  let content_type = "text/plain"
  let input_of_string x = { foo = x }
  let string_of_output x = Base.Printf.sprintf "%s, %s" x.bar x.request
  let is_success output = output.is_success
  let handle_request context input = { bar = input.foo; is_success = true; request = context.Aws_lambda_runtime.Context.request_id }
end

module Lambda = Aws_lambda_runtime.Runtime.Make (Foo)

let () =
  Lambda.invoke_handler ()

```

As long as your module matches the
[handler.mli](https://github.com/cyocum/aws_lambda_runtime/blob/cohttp_eio/lib/handler.mli)
file's sigature, you should be fine.

# Smoke Testing

To smoke test this, I ran it under [AWS Lambda Runtime Intrface
Emulation](https://github.com/aws/aws-lambda-runtime-interface-emulator). I
used the `al2023` provided runtime. To get that to compile and run
correctly, I had to go the long road which you can see in the provided
Dockerfile below.  Another workaround is to statically compiled your
handler binary. Although, this could have unintended network side
effects so you are on your own if you do that.

One thing to keep in mind with this is that you will need to run it in
a directory above both `aws_lambda_runtime` and your handler
code. If/When this library appears in opam, that will not be necessary.

```
# Stage 1 build
FROM public.ecr.aws/lambda/provided:latest AS builder
ENTRYPOINT [ "/bin/bash", "-lc" ]

RUN dnf install -y \
      gcc gcc-c++ glibc-devel make m4 patch tar unzip git pkgconfig \
      libev-devel openssl-devel gmp-devel bzip2-devel bzip2 \
    && dnf clean all

RUN curl -fsSL https://raw.githubusercontent.com/ocaml/opam/master/shell/install.sh -o /tmp/install-opam.sh \
    && printf '/usr/local/bin\n' | sh /tmp/install-opam.sh \
    && rm -f /tmp/install-opam.sh

ENV OPAMROOT=/opt/opam \
    OPAMYES=1

RUN opam init --disable-sandboxing --bare \
    && opam switch create lambda-5.5 5.5.2

WORKDIR /src

COPY --chown=opam:opam aws_lambda_runtime /src/aws_lambda_runtime
COPY --chown=opam:opam aws_lambda_test /src/aws_lambda_test

RUN --mount=type=cache,target=/opt/opam/download-cache \
    eval $(opam env) \
    && opam update \
    && opam install -y base yojson cohttp cohttp-eio http eio_main \
    && opam pin add -y aws_lambda_runtime /src/aws_lambda_runtime

RUN eval $(opam env) \
    && cd /src/aws_lambda_test \
    && dune build

# Stage 2 Copy build into Linux Runtime
FROM public.ecr.aws/lambda/provided:latest
COPY --from=builder /src/aws_lambda_test/_build/default/bin/main.exe /var/runtime/bootstrap
RUN chmod +x /var/runtime/bootstrap

CMD [ "Foo.handle_request" ]
```

You can run the emulator like below. I assume that you used the above
Dockerfile example.

```
docker run --rm -p 9000:8080 ocaml-lambda-test
```

In another terminal run:

```
curl -XPOST "http://localhost:9000/2015-03-31/functions/function/invocations"   -H "Content-Type: text/plain"   -d "foo"
```

and you should get output like this:

```
foo, 7023c62c-d7b5-44fa-92de-4fad6aebfe15
```

# Warranty

This comes with NO WARRANTY and NO SUPPORT. Use this is at your own risk.

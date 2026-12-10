(lang dune 3.20)

(name aws_lambda_runtime)

(maintenance_intent "(latest)")
 
(generate_opam_files true)

(authors "Christina Yocum <christinayocum76@gmail.com>")

(maintainers "Christina Yocum <christinayocum76@gmail.com>")

(license MIT)

(homepage "https://github.com/cyocum/aws_lambda_runtime")

(bug_reports "https://github.com/cyocum/aws_lambda_runtime/issues")

(source (github cyocum/aws_lambda_runtime))
 
(package
 (name aws_lambda_runtime)
 (synopsis "A runtime for the AWS Lambda ecosystem for OCaml")
 (depends
   ocaml
   base
   cohttp
   yojson
   cohttp-eio
   http
   (eio (>= 1.7))
   (eio_main (>= 1.7))))

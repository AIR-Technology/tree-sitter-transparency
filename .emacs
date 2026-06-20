;;
;; tree sitter (for Transparency highlighting and parsing)
;; uses the built-in treesit package / tree-sitter support
;; load from your .emacs file, e.g.:
;;    (load "~/workspace/tree-sitter-transparency/.emacs")
;;
;; Highlighting taxonomy is ported from the (frozen) vscode TextMate grammar
;; in transparency-vscode/syntaxes/transparency.tmLanguage.json.  The grammar
;; aliases most keywords to a single `keyword' node, so categories that
;; TextMate distinguished (control vs storage vs modifier, builtin families,
;; operator classes) are recovered here with #match predicates over node text.
;;

(require 'treesit)

;;
;; Custom faces: one per TextMate scope-category that has no exact standard
;; counterpart.  Each inherits a sensible default so highlighting looks right
;; immediately; recolor any of these to taste without touching the rules.
;;
(defface transparency-storage-face
  '((t :inherit font-lock-keyword-face))
  "Storage/definition keywords (function, class, method, ctor, var, type...)."
  :group 'transparency)

(defface transparency-modifier-face
  '((t :inherit font-lock-keyword-face :slant italic))
  "Storage modifiers (export, export!, shared, const, common)."
  :group 'transparency)

(defface transparency-flow-operator-face
  '((t :inherit font-lock-operator-face :weight bold))
  "Dataflow / reference-flow operators (<~ ~> <- ->)."
  :group 'transparency)

(defface transparency-io-operator-face
  '((t :inherit font-lock-operator-face :weight bold))
  "Stream IO operators (<:: <::: >:: <:j: :j:>)."
  :group 'transparency)

(defface transparency-io-literal-face
  '((t :inherit font-lock-string-face))
  "IO literals and IO flags (<:tag:> , @stdout, @utf8 ...)."
  :group 'transparency)

(define-derived-mode transparency-mode prog-mode "Transparency"
  "Major mode for editing Transparency source files using Tree-sitter."
  (when (treesit-ready-p 'transparency)
    (treesit-parser-create 'transparency)

    ;; Levels: 1 minimal, 4 maximal.  We default to 4 so the full taxonomy
    ;; shows; dial down with `treesit-font-lock-level' if it feels busy.
    (setq-local treesit-font-lock-feature-list
                '(;; level 1
                  (comment preprocessor)
                  ;; level 2
                  (keyword string type)
                  ;; level 3
                  (definition function builtin constant number io property)
                  ;; level 4
                  (operator variable bracket delimiter)))
    (setq-local treesit-font-lock-level 4)

    (setq-local treesit-font-lock-settings
                (treesit-font-lock-rules

                 :default-language 'transparency

                 ;; ---- comments ----
                 :feature 'comment
                 '((comment) @font-lock-comment-face)

                 ;; ---- preprocessor: pragmas (#echo ...) and imports ----
                 :feature 'preprocessor
                 '((pragma "#" @font-lock-preprocessor-face)
                   (pragma (keyword) @font-lock-preprocessor-face)
                   (import_directive (keyword) @font-lock-preprocessor-face)
                   (import_directive (identifier) @font-lock-constant-face))

                 ;; ---- keywords ----
                 ;; Specific categories FIRST; the generic fallback (default
                 ;; :override nil) then colors only the keywords left over
                 ;; (control flow, fork/spawn, share/unshare, import...).
                 :feature 'keyword
                 '(;; storage / definition keywords
                   ((keyword) @transparency-storage-face
                    (:match "\\(\\`\\(function\\|entry\\|class\\|node\\|method\\|circuit\\|type\\|constant\\|enum\\|var\\|ref\\|trigger\\|implements\\)\\'\\)\\|\\(ctor\\|dtor\\|fire\\)\\'" @transparency-storage-face))
                   ;; storage modifiers
                   ((keyword) @transparency-modifier-face
                    (:match "\\`\\(export!?\\|shared\\|const\\|common\\)\\'" @transparency-modifier-face))
                   ;; everything else that is a keyword (control flow etc.)
                   (keyword) @font-lock-keyword-face
                   (this_expression) @font-lock-keyword-face)

                 ;; ---- types ----
                 :feature 'type
                 '((simple_type) @font-lock-type-face
                   (typeunit (identifier) @font-lock-type-face)
                   (base_specifier (identifier) @font-lock-type-face)
                   (element_type :anchor ["vector" "deque" "pqueue" "wire" "set" "ordset"
                                          "list" "table" "idxmap" "in" "out"] @font-lock-type-face)
                   (keyval_type :anchor ["ordmap" "map"] @font-lock-type-face)
                   (tensor_type "tensor" @font-lock-type-face)
                   (enum_definition (typespec) @font-lock-type-face))

                 ;; ---- definition names (structural; not possible in TextMate) ----
                 :feature 'definition
                 '((function_definition (identifier) @font-lock-function-name-face)
                   (method_definition (identifier) @font-lock-function-name-face)
                   (class_definition (identifier) @font-lock-type-face)
                   (circuit_definition (identifier) @font-lock-type-face)
                   (type_definition (identifier) @font-lock-type-face)
                   (constant_definition (identifier) @font-lock-constant-face)
                   (enum_definition (id_list (identifier) @font-lock-constant-face)))

                 ;; ---- calls and member access ----
                 :feature 'function
                 '((call_expression (identifier) @font-lock-function-call-face)
                   (method_expression (identifier) @font-lock-function-call-face))

                 :feature 'property
                 '((select_expression (identifier) @font-lock-property-use-face))

                 ;; ---- variable / parameter names ----
                 :feature 'variable
                 '((variable_definition (id_list (identifier) @font-lock-variable-name-face))
                   (comprehension_definition (id_list (identifier) @font-lock-variable-name-face))
                   (namedtypespec (identifier) @font-lock-variable-name-face))

                 ;; ---- builtins (@fwd, @tensor_*, $realtime ...) ----
                 :feature 'builtin
                 '((builtin) @font-lock-builtin-face)

                 ;; ---- constants ----
                 :feature 'constant
                 '((boolean_literal) @font-lock-constant-face
                   (codepoint_literal) @font-lock-constant-face)

                 ;; ---- numbers ----
                 :feature 'number
                 '((number_literal) @font-lock-number-face)

                 ;; ---- strings / regex / raw ----
                 :feature 'string
                 '((string_literal) @font-lock-string-face
                   (symbol_literal) @font-lock-string-face
                   (rawstring_literal) @font-lock-string-face
                   (regex_literal) @font-lock-regexp-face)

                 ;; ---- io: literals, flags, stream + flow operators ----
                 :feature 'io
                 '((io_literal) @transparency-io-literal-face
                   (ioflag_literal) @transparency-io-literal-face
                   ["<::" "<:::" ">::" "<:j:" ":j:>"] @transparency-io-operator-face
                   ["<~" "~>" "<-" "->"] @transparency-flow-operator-face)

                 ;; ---- general operators ----
                 ;; Bare < > are scoped to binary_expression so typetuple
                 ;; angle brackets (langle/rangle nodes) are not miscolored.
                 :feature 'operator
                 '((binary_expression ["<" ">"] @font-lock-operator-face)
                   ["==" "!=" "<=" ">=" "||" "&&" "!"
                    "|" "^" "~" "&" "+" "-" "*" "/" "%" "++" "--" "\\\\"
                    "=" "<~=" "~>=" "+=" "-=" "*=" "/=" "%=" "|=" "&=" "^=" "~="
                    "?" "??" ":"] @font-lock-operator-face
                   (select_expression "." @font-lock-punctuation-face))

                 ;; ---- brackets and delimiters ----
                 :feature 'bracket
                 '(["(" ")" "[" "]" "{" "}"] @font-lock-bracket-face
                   (langle) @font-lock-bracket-face
                   (rangle) @font-lock-bracket-face)

                 :feature 'delimiter
                 '(["," ";"] @font-lock-delimiter-face)

                 ))

    (setq-local treesit-simple-indent-rules
      '((transparency

         ;; Closing braces align with their opening control structure
         ((node-is "}") parent-bol 0)
         ((node-is ")") parent-bol 0)
         ((node-is "]") parent-bol 0)

         ;; Top-level constructs start at column 0
         ((parent-is "source_file") parent-bol 0)

         ;; Opening braces for all definition types align with their parent
         ((and (parent-is "function_definition") (node-is "body")) parent-bol 0)
         ((and (parent-is "class_definition") (node-is "class_body")) parent-bol 0)
         ((and (parent-is "method_definition") (node-is "body")) parent-bol 0)
         ((and (parent-is "ctor_definition") (node-is "body")) parent-bol 0)
         ((and (parent-is "dtor_definition") (node-is "body")) parent-bol 0)
         ((and (parent-is "fire_definition") (node-is "body")) parent-bol 0)
         ((and (parent-is "circuit_definition") (node-is "scope")) parent-bol 0)

         ;; Control flow statements - opening braces align with control keyword
         ((and (parent-is "if_statement") (node-is "controlled")) parent-bol 0)
         ((and (parent-is "for_statement") (node-is "controlled")) parent-bol 0)
         ((and (parent-is "for_in_statement") (node-is "controlled")) parent-bol 0)
         ((and (parent-is "while_statement") (node-is "controlled")) parent-bol 0)
         ((and (parent-is "do_statement") (node-is "controlled")) parent-bol 0)
         ((and (parent-is "switch_statement") (node-is "controlled")) parent-bol 0)

         ;; When 'controlled' contains a scope, align the scope with the control statement
         ((n-p-gp "scope" "controlled" nil) parent-bol 0)

         ;; Content inside braces gets indented
         ((parent-is "scope") parent-bol 2)
         ((parent-is "class_body") parent-bol 2)

         ;; Content inside controlled statements that aren't scopes
         ((n-p-gp nil "controlled" nil) parent-bol 2)

         ;; Body can be either scope or semicolon - handle scope case
         ((and (parent-is "body") (node-is "scope")) parent-bol 0)
         ((parent-is "body") parent-bol 2)

         ;; Default case - indent by 2 spaces from parent
         ((parent-is ".+") parent-bol 2)

         )))

    (setq-local indent-line-function #'treesit-simple-indent)

    )

  (treesit-major-mode-setup))

(add-to-list 'auto-mode-alist '("\\.t$" . transparency-mode))

;; Comment filling support for Transparency mode
(add-hook 'transparency-mode-hook
  '(lambda ()
     (set-fill-column 80)
     (setq case-fold-search nil)
     (setq indent-tabs-mode nil)

     ;; Override prog-mode's M-q binding to use fill-paragraph for comments
     (local-set-key (kbd "M-q") 'fill-paragraph)

     ;; Set up comment syntax for both // and /* */ style comments
     (setq-local comment-start "// ")
     (setq-local comment-end "")
     (setq-local comment-start-skip "\\(//+\\|/\\*+\\)\\s *")
     (setq-local comment-end-skip "\\s *\\(\\*+/\\)?")

     ;; Multi-line comment support
     (setq-local comment-multi-line t)
     (setq-local comment-continue " * ")

     ;; Enable adaptive filling for comments
     (setq-local adaptive-fill-mode t)
     (setq-local adaptive-fill-regexp "[ \t]*\\(//+[ \t]*\\|\\*+[ \t]*\\)")
     (setq-local adaptive-fill-first-line-regexp "[ \t]*\\(//+[ \t]*\\|/\\*+[ \t]*\\)")

     ;; Paragraph boundaries for comments
     (setq-local paragraph-start
                 (concat "\\s-*\\(//\\|\\*\\|/\\*\\)?\\s-*$\\|" paragraph-start))
     (setq-local paragraph-separate
                 (concat "\\s-*\\(//\\|\\*\\)?\\s-*$\\|" paragraph-separate))
     ) 't)

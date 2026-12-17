;;; ia-writer.el --- Calm, focused writing for Markdown and Org  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Lili Karashchuk

;; Author: Lili Karashchuk
;; URL: https://github.com/lambdaloop/ia-writer-emacs
;; Version: 0.3
;; Package-Requires: ((emacs "30.1"))
;; Keywords: wp, convenience

;; This file is not part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; `ia-writer-mode' is a buffer-local minor mode inspired by the
;; principles of iA Writer.  It replaces olivetti-style centring with:
;;
;; - one centred column of text (`ia-writer-line-length' characters)
;; - markup that stays visible but is dimmed; headings at text size
;; - focus mode: dim everything but the current sentence, paragraph
;;   or heading section
;; - typewriter scrolling
;; - style check: strike through fillers, redundancies and clichés
;; - parts-of-speech colouring (spaCy via ia-pos.py, or word lists)
;; - a minimal mode line: buffer name and selection-aware word count,
;;   fading while you type
;;
;; It doesn't change fonts, the cursor, or your theme: colours are
;; derived from the current theme and applied with buffer-local face
;; remapping.
;;
;; Usage:
;;
;;     (global-ia-writer-mode 1)   ; all `ia-writer-major-modes' buffers
;;     ;; or per mode:
;;     (add-hook 'markdown-mode-hook #'ia-writer-mode 90)
;;
;; Commands live in `ia-writer-command-map', bound to
;; `ia-writer-keymap-prefix' (default C-c w) inside writer buffers:
;;
;;   f  focus: off -> sentence -> paragraph -> section
;;   F  choose a focus scope                   t  typewriter scrolling
;;   s  style check                            n/N next/prev style issue
;;   h  parts-of-speech colours                H  choose POS classes
;;   c  detailed stats (incl. reading time)    g  word goal
;;   p  preview (eww)                          e  export
;;   m  toggle your usual mode line            < > =  narrower / wider / reset
;;   C-c { / C-c }  narrow / widen (repeat `{' or `}' to keep going)

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'color)
(require 'face-remap)

(defvar ia-writer--dir
  (file-name-directory (or load-file-name buffer-file-name default-directory))
  "Directory containing ia-writer.el (and ia-pos.py).")

;;;; Customization

(defgroup ia-writer nil
  "Calm, focused writing for Markdown and Org."
  :group 'wp
  :prefix "ia-writer-")

(defcustom ia-writer-line-length 72
  "Width of the text column: characters, or a fraction (0-1) of the window."
  :type '(choice (integer :tag "Characters") (float :tag "Fraction of window")))

(defcustom ia-writer-major-modes '(markdown-mode org-mode)
  "Major modes (and derived modes) where `global-ia-writer-mode' turns on."
  :type '(repeat symbol))

(defcustom ia-writer-major-modes-exceptions nil
  "Major modes where `global-ia-writer-mode' never turns on."
  :type '(repeat symbol))

(defcustom ia-writer-fringes-outside-margins t
  "Keep fringes at the window edges instead of next to the text."
  :type 'boolean)

(defcustom ia-writer-local-effects nil
  "Functions called with 1 when the mode turns on and -1 when it turns off.
Minor modes such as `variable-pitch-mode' or `mixed-pitch-mode' work here."
  :type '(repeat function))

(defcustom ia-writer-mode-enable-hook nil
  "Hook run when `ia-writer-mode' is enabled."
  :type 'hook)

(defcustom ia-writer-mode-disable-hook nil
  "Hook run when `ia-writer-mode' is disabled."
  :type 'hook)

(defcustom ia-writer-heading-outdent 2
  "Columns by which headings stick out to the left of the body text.
0 keeps headings flush with the text."
  :type 'integer)

(defcustom ia-writer-line-spacing nil
  "Line spacing in writer buffers, or nil (default) to leave it alone."
  :type '(choice (const :tag "Unchanged" nil) number))

(defcustom ia-writer-flat-headings t
  "When non-nil, show headings bold at text size in the default colour."
  :type 'boolean)

(defcustom ia-writer-mode-line t
  "When non-nil, use the minimal writer mode line."
  :type 'boolean)

(defcustom ia-writer-fade-mode-line t
  "Fade the mode line while typing."
  :type 'boolean)

(defcustom ia-writer-fade-delay 1.5
  "Idle seconds after which a faded mode line comes back."
  :type 'number)

(defcustom ia-writer-disable-modes '(display-line-numbers-mode hl-line-mode org-indent-mode)
  "Minor modes turned off in writer buffers (restored when leaving).
Org's `org-indent-mode' would indent text by outline level, which would
break the flush column, so it is off by default."
  :type '(repeat symbol))

(defcustom ia-writer-focus-pause-modes '(flyspell-mode spell-fu-mode jinx-mode)
  "Minor modes paused while focus mode is on."
  :type '(repeat symbol))

(defcustom ia-writer-smart-return t
  "When non-nil, RET continues lists and quotes and ends them on an empty item.
Other RET presses use the binding RET would otherwise have."
  :type 'boolean)

(defcustom ia-writer-keymap-prefix "C-c w"
  "Key prefix for `ia-writer-command-map' in writer buffers (nil for none).
Set this before `ia-writer' is loaded."
  :type '(choice (const nil) key))

(defcustom ia-writer-wpm 238
  "Reading speed (words per minute) for reading-time estimates."
  :type 'integer)

(defcustom ia-writer-pos-backend 'auto
  "Parts-of-speech backend: `auto', `spacy' or `heuristic'."
  :type '(choice (const auto) (const spacy) (const heuristic)))

(defcustom ia-writer-pos-script (expand-file-name "ia-pos.py" ia-writer--dir)
  "Path to the spaCy helper script."
  :type 'file)

(defcustom ia-writer-pos-classes '(adj noun adv verb conj)
  "Parts of speech that are highlighted."
  :type '(set (const adj) (const noun) (const adv) (const verb) (const conj)))

(defcustom ia-writer-style-categories '(fillers redundancies cliches)
  "Style check categories that are active."
  :type '(set (const fillers) (const redundancies) (const cliches)))

(defcustom ia-writer-style-custom-patterns nil
  "Extra style patterns: plain strings or (regexp . \"RE\")."
  :type '(repeat (choice string (cons (const regexp) regexp))))

(defcustom ia-writer-style-exceptions nil
  "Lower-case phrases never flagged by style check."
  :type '(repeat string))

;;;; Faces and theme-derived colours

(defface ia-writer-markup '((t :inherit shadow)) "Dimmed markup characters.")
(defface ia-writer-focus-dim '((t :inherit shadow)) "Text outside the focus.")
(defface ia-writer-style '((t :inherit shadow :strike-through t)) "Style check hits.")
(defface ia-writer-done '((t :inherit shadow :strike-through t)) "Completed tasks.")
(defface ia-writer-pos-adj
  '((((background dark)) :foreground "#C99A6B") (t :foreground "#9A6635")) "Adjectives.")
(defface ia-writer-pos-noun
  '((((background dark)) :foreground "#E5737B") (t :foreground "#C6343E")) "Nouns.")
(defface ia-writer-pos-adv
  '((((background dark)) :foreground "#C38BE0") (t :foreground "#8E44B5")) "Adverbs.")
(defface ia-writer-pos-verb
  '((((background dark)) :foreground "#5AAEF0") (t :foreground "#1C72C6")) "Verbs.")
(defface ia-writer-pos-conj
  '((((background dark)) :foreground "#79C47C") (t :foreground "#3A8A3D")) "Conjunctions.")

(defconst ia-writer--markup-faces
  '(markdown-markup-face markdown-header-delimiter-face markdown-header-rule-face
    markdown-list-face markdown-url-face markdown-reference-face
    markdown-language-keyword-face markdown-language-info-face
    markdown-html-tag-name-face markdown-html-tag-delimiter-face
    markdown-html-attr-name-face markdown-html-attr-value-face
    markdown-html-entity-face markdown-comment-face markdown-hr-face
    markdown-metadata-key-face markdown-footnote-marker-face markdown-gfm-checkbox-face
    org-meta-line org-document-info-keyword org-block-begin-line org-block-end-line
    org-drawer org-special-keyword org-property-value org-tag org-date
    org-checkbox org-ellipsis org-footnote)
  "Faces dimmed in writer buffers.")

(defconst ia-writer--heading-faces
  (append '(markdown-header-face org-document-title)
          (cl-loop for i from 1 to 6 collect (intern (format "markdown-header-face-%d" i)))
          (cl-loop for i from 1 to 8 collect (intern (format "org-level-%d" i))))
  "Faces flattened to text size when `ia-writer-flat-headings' is non-nil.")

(defvar-local ia-writer--colors nil "Colours derived from the current theme.")
(defvar-local ia-writer--remaps nil "Face remapping cookies.")

(defun ia-writer--blend (c1 c2 alpha)
  "Mix colour C1 into C2 with weight ALPHA, or nil if not possible."
  (let ((a (ignore-errors (color-name-to-rgb c1)))
        (b (ignore-errors (color-name-to-rgb c2))))
    (when (and a b)
      (apply #'color-rgb-to-hex
             (append (cl-mapcar (lambda (x y) (+ (* alpha x) (* (- 1 alpha) y))) a b)
                     '(2))))))

(defun ia-writer--compute-colors ()
  "Derive writer colours from the default face."
  (let* ((fg (face-foreground 'default nil t))
         (bg (face-background 'default nil t))
         (shadow (or (face-foreground 'shadow nil t) "gray50")))
    (list :fg fg :bg bg
          :dim (or (ia-writer--blend fg bg 0.42) shadow)
          :faint (or (ia-writer--blend fg bg 0.22) shadow)
          :fade (or (ia-writer--blend fg bg 0.10) shadow))))

(defun ia-writer--remap (face &rest props)
  "Buffer-locally remap FACE with PROPS."
  (push (apply #'face-remap-add-relative face props) ia-writer--remaps))

(defun ia-writer--apply-faces ()
  "Install buffer-local face remaps derived from the current theme."
  (mapc #'face-remap-remove-relative ia-writer--remaps)
  (setq ia-writer--remaps nil
        ia-writer--colors (ia-writer--compute-colors))
  (let* ((c ia-writer--colors)
         (dim (plist-get c :dim))
         (dimmed (list :foreground dim :weight 'normal :slant 'normal :underline nil)))
    (dolist (f ia-writer--markup-faces) (apply #'ia-writer--remap f dimmed))
    (ia-writer--remap 'ia-writer-markup :foreground dim)
    (ia-writer--remap 'ia-writer-style :foreground dim)
    (ia-writer--remap 'ia-writer-done :foreground dim)
    (ia-writer--remap 'ia-writer-focus-dim :foreground (plist-get c :faint))
    (when ia-writer-flat-headings
      (dolist (f ia-writer--heading-faces)
        (ia-writer--remap f :foreground (plist-get c :fg) :height 1.0 :weight 'bold)))
    (when ia-writer-mode-line
      (dolist (f '(mode-line mode-line-active mode-line-inactive))
        (ia-writer--remap f :background (plist-get c :bg) :foreground dim
                          :box nil :overline nil :underline nil))
      (ia-writer--remap 'mode-line-inactive :foreground (plist-get c :faint)))))

(defun ia-writer--refresh-all (&rest _)
  "Recompute colours in all writer buffers (after a theme change)."
  (dolist (b (buffer-list))
    (with-current-buffer b
      (when (bound-and-true-p ia-writer-mode)
        (ia-writer--apply-faces)))))

;;;; Helpers

(defvar ia-writer--space-cache (make-vector 64 nil))

(defun ia-writer--spaces (n)
  "A shared string of N spaces."
  (let ((n (max 0 n)))
    (if (< n 64)
        (or (aref ia-writer--space-cache n)
            (aset ia-writer--space-cache n (make-string n ?\s)))
      (make-string n ?\s))))

(defconst ia-writer--item-re
  "[ \t]*\\(?:[-+*]\\|[0-9]+[.)]\\)\\(?: \\[[ xX-]\\]\\)? "
  "Regexp for a list item marker at the beginning of a line.")

(defvar org-indent-mode)

(defun ia-writer--org-indent-p ()
  "Non-nil when this is an Org buffer with `org-indent-mode' on."
  (and (bound-and-true-p org-indent-mode) (derived-mode-p 'org-mode)))

(defun ia-writer--prefix-region (beg end)
  "Outdent headings between BEG and END (jit-lock function).
Body lines get `ia-writer-heading-outdent' columns of line and wrap
prefix, heading lines (and their wrapped lines) get none."
  (let ((pad (ia-writer--spaces ia-writer-heading-outdent))
        (head (if (derived-mode-p 'org-mode) "\\*+ " "#+ ")))
    (save-excursion
      (save-match-data
        (goto-char end)
        (setq end (min (point-max) (1+ (line-end-position))))
        (goto-char beg)
        (setq beg (line-beginning-position))
        (goto-char beg)
        (with-silent-modifications
          (while (< (point) end)
            (let ((p (if (looking-at head) "" pad))
                  (le (min (point-max) (1+ (line-end-position)))))
              (put-text-property (point) le 'line-prefix p)
              (put-text-property (point) le 'wrap-prefix p)
              (when (/= 0 (forward-line 1)) (goto-char end)))))))
    `(jit-lock-bounds ,beg . ,end)))

;;;; Extra font-lock

(defconst ia-writer--code-faces
  '(markdown-code-face markdown-inline-code-face markdown-pre-face
    markdown-language-keyword-face markdown-url-face
    org-code org-verbatim org-block org-block-begin-line org-meta-line)
  "Faces that mark code; style check and POS skip them.")

(defun ia-writer--in-code-p (pos)
  "Non-nil if POS carries a code face."
  (let ((f (get-text-property pos 'face)))
    (cl-some (lambda (x) (memq x ia-writer--code-faces))
             (if (listp f) f (list f)))))

(defconst ia-writer--done-re
  "^[ \t]*\\(?:[-+*]\\|[0-9]+[.)]\\) \\[[xX]\\] \\(.*\\)$")

(defconst ia-writer--org-emph-re
  "\\(?:^\\|[[:space:]('\"{]\\)\\([*/_=~+]\\)[^[:space:]*/_=~+]\\(?:[^\n]*?[^[:space:]]\\)??\\(\\1\\)")

(defun ia-writer--org-emphasis-matcher (limit)
  "Font-lock matcher for Org emphasis markers up to LIMIT."
  (let (found)
    (while (and (not found) (re-search-forward ia-writer--org-emph-re limit t))
      (let ((mb (match-beginning 1)) (me (match-end 2)))
        (if (save-match-data
              (and (or (>= me (line-end-position))
                       (memq (char-after me)
                             '(?\s ?\t ?- ?. ?, ?: ?! ?? ?\; ?' ?\" ?\) ?} ?\[)))
                   (not (ia-writer--in-code-p mb))))
            (setq found t)
          (goto-char (1+ mb)))))
    found))

(defvar-local ia-writer--keywords nil)

(defun ia-writer--org-star-matcher (limit)
  "Match heading stars up to LIMIT, group 1 being the stars to dim.
With `org-indent-mode' the leading stars are hidden (`org-hide'), so only
the last one is matched; dimming the rest would make them show again."
  (when (re-search-forward "^\\(\\*+\\) " limit t)
    (when (ia-writer--org-indent-p)
      (set-match-data (list (match-beginning 0) (match-end 0)
                            (1- (match-end 1)) (match-end 1))))
    t))

(defun ia-writer--make-keywords ()
  "Extra font-lock keywords for the current major mode."
  (append
   `((,ia-writer--done-re (1 'ia-writer-done prepend)))
   (when (derived-mode-p 'org-mode)
     '((ia-writer--org-star-matcher (1 'ia-writer-markup prepend))
       (ia-writer--org-emphasis-matcher (1 'ia-writer-markup prepend)
                                        (2 'ia-writer-markup prepend))))))

;;;; Column and margins
;;
;; The pixel arithmetic and split-window handling follow olivetti.el
;; (Paul W. Rankin), which keeps margins balanced through splits,
;; fringes and text scaling.

(defvar ia-writer--updating nil)
(defvar-local ia-writer-mode nil)

(defcustom ia-writer-minimum-line-length 20
  "Minimum text width in columns."
  :type 'integer)

(defvar ia-writer--width-repeat-map
  (let ((map (make-sparse-keymap)))
    (define-key map "{" #'ia-writer-decrease-width)
    (define-key map "}" #'ia-writer-increase-width)
    map)
  "Keys that repeat the width commands after `C-c {' or `C-c }'.")

(defvar-local ia-writer--width nil
  "Buffer-local column width override (see `ia-writer-adjust-width').")

(defvar-local ia-writer--split-preferred nil
  "Value of `split-window-preferred-function' before enabling the mode.")

(defun ia-writer--text-scale ()
  "Current text scale as a float.
Read from the `default' face remapping, like olivetti, because
`window-font-width' is not updated yet when `text-scale-mode-hook' runs."
  (let ((h (plist-get (cadr (assq 'default face-remapping-alist)) :height)))
    (cond ((integerp h) (/ h 100.0))
          ((numberp h) (float h))
          (t 1.0))))

(defun ia-writer--columns (win)
  "Text width in columns for WIN."
  (let ((w (or ia-writer--width ia-writer-line-length)))
    (if (floatp w)
        (floor (* w (/ (window-body-width win t)
                       (max 1.0 (ia-writer--text-scale)))))
      w)))

(defun ia-writer-reset-window (win)
  "Remove ia-writer's margins and parameters from WIN."
  (when (eq (window-parameter win 'split-window) 'ia-writer-split-window)
    (set-window-parameter win 'split-window nil))
  (when (window-parameter win 'ia-writer)
    (set-window-margins win nil nil)
    (set-window-fringes win nil nil nil)
    (set-window-parameter win 'min-margins nil)
    (set-window-parameter win 'ia-writer-fringes nil)
    (set-window-parameter win 'ia-writer nil)))

(defun ia-writer-reset-all-windows ()
  "Remove ia-writer's margins from every window."
  (walk-windows #'ia-writer-reset-window nil t))

(defun ia-writer-split-window (&optional window size side pixelwise)
  "Reset margins, then `split-window' WINDOW with SIZE, SIDE and PIXELWISE."
  (ia-writer-reset-all-windows)
  (split-window window size side pixelwise))

(defun ia-writer-split-window-sensibly (&optional window)
  "Like `ia-writer-split-window', but call `split-window-sensibly'."
  (ia-writer-reset-all-windows)
  (funcall (or ia-writer--split-preferred #'split-window-sensibly) window))

(defun ia-writer--available-columns (win)
  "Columns WIN could show if it had no margins.
Computed from the window's total pixel width rather than from
`window-body-width' plus the current margins: when a window shrinks
below its old margins the body width is clamped to 0, which would
overstate the room and leave the margins too wide."
  (let* ((frame (window-frame win))
         (cw (frame-char-width frame))
         (gui (display-graphic-p frame))
         (fringes (window-fringes win))
         (divider (window-right-divider-width win))
         (px (- (window-pixel-width win)
                divider
                (window-scroll-bar-width win)
                (if gui (+ (nth 0 fringes) (nth 1 fringes)) 0)
                ;; a TTY draws a one-column border between side-by-side
                ;; windows when there is no divider
                (if (and (not gui) (= divider 0)
                         (not (window-at-side-p win 'right)))
                    cw 0))))
    (max 0 (/ px cw))))

(defun ia-writer--set-margins (win)
  "Centre the text column in WIN.
Margins are computed in window columns and always add up, so the column
stays balanced through splits, fringes and text scaling."
  (let* (;; Note: don't use `line-number-display-width' here — it forces
         ;; redisplay, which re-enters this function while margins are
         ;; being set.  Estimate the number column from the visible text.
         (lnum (if (bound-and-true-p display-line-numbers)
                   (+ 2 (length (number-to-string
                                 (save-excursion
                                   (goto-char (or (window-end win t) (point-max)))
                                   (line-number-at-pos)))))
                 0))
         (fringes (window-fringes win))
         (avail (ia-writer--available-columns win))
         (columns (max ia-writer-minimum-line-length (ia-writer--columns win)))
         (gutter ia-writer-heading-outdent)
         ;; the same number of columns, expressed in unscaled cells
         (scaled (ceiling (* columns (ia-writer--text-scale))))
         (want (+ scaled gutter))
         (extra (max 0 (- avail want)))
         ;; body text is indented by the outdent, so shift the whole block
         ;; left by half of it to keep the body column itself centred
         (shift (floor gutter 2))
         (left0 (+ (floor extra 2) lnum (- shift)))
         (right0 (+ (- extra (floor extra 2)) shift))
         (left (max 0 left0))
         (right (max 0 (+ right0 (min 0 left0))))
         (left (max 0 (- left (min 0 right0)))))
    (when (and ia-writer-fringes-outside-margins
               (not (window-parameter win 'ia-writer-fringes))
               (not (nth 2 fringes)))
      ;; these calls can re-trigger the window hooks; do them once
      (set-window-fringes win nil nil t)
      (set-window-parameter win 'ia-writer-fringes t))
    (unless (equal (window-parameter win 'min-margins) '(0 . 0))
      (set-window-parameter win 'min-margins '(0 . 0)))
    (unless (equal (window-margins win) (cons left right))
      (set-window-margins win left right))
    (unless (window-parameter win 'ia-writer)
      (set-window-parameter win 'ia-writer t))
    (unless (eq (window-parameter win 'split-window) 'ia-writer-split-window)
      (set-window-parameter win 'split-window 'ia-writer-split-window))))

(defun ia-writer--set-window (win-or-frame)
  "Balance margins for WIN-OR-FRAME.
Guarded against re-entry: changing margins can itself change window sizes."
  (when (not ia-writer--updating)
   (let ((ia-writer--updating t))
    (if (framep win-or-frame)
        (mapc #'ia-writer--set-window (get-buffer-window-list nil nil win-or-frame))
      (with-selected-window win-or-frame
        (if (and ia-writer-mode (not (window-minibuffer-p win-or-frame)))
            (ia-writer--set-margins win-or-frame)
          (ia-writer-reset-window win-or-frame)))))))

(defun ia-writer--set-buffer-windows ()
  "Balance margins in all visible windows showing the current buffer."
  (unless ia-writer--updating
    (let ((ia-writer--updating t))
      ;; `ia-writer--set-window' is a no-op while `ia-writer--updating'
      ;; is bound, so set the margins directly.
      (dolist (win (get-buffer-window-list nil nil t))
        (unless (window-minibuffer-p win)
          (ia-writer--set-margins win))))))

(defun ia-writer--update-window (win)
  "Update or reset the margins of WIN (callers handle re-entry)."
  (with-current-buffer (window-buffer win)
    (if ia-writer-mode
        (ia-writer--set-margins win)
      (ia-writer-reset-window win))))

(defun ia-writer--update-windows (&optional frame)
  "Update all windows on FRAME (or every frame)."
  (unless ia-writer--updating
    (let ((ia-writer--updating t))
      (dolist (f (if (framep frame) (list frame) (frame-list)))
        (dolist (w (window-list f 'nomini))
          (ia-writer--update-window w))))))

(defun ia-writer--text-scale-changed ()
  "Re-centre after a text-scale change.
The hook can run before the new font metrics exist, so rebalance now
and again once the display has caught up."
  (when ia-writer-mode
    (ia-writer--set-buffer-windows)
    (run-at-time 0 nil #'ia-writer--refresh-buffer-windows (current-buffer))))

(defun ia-writer--refresh-buffer-windows (buf)
  "Balance margins in BUF once it is actually displayed."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (when ia-writer-mode (ia-writer--set-buffer-windows)
            (ia-writer--update-windows)))))

(defun ia-writer-adjust-width (amount)
  "Widen the text column by AMOUNT characters; without a prefix, reset it."
  (interactive "P")
  (let ((now (ia-writer--columns (selected-window))))
    (setq ia-writer--width
          (and amount (max ia-writer-minimum-line-length
                           (+ now (prefix-numeric-value amount))))))
  (ia-writer--set-buffer-windows)
  ;; keep `{' and `}' live so C-c } } } ... keeps adjusting
  (set-transient-map ia-writer--width-repeat-map t)
  (message "Text width: %d" (ia-writer--columns (selected-window))))

(defun ia-writer-increase-width ()
  "Widen the text column by 2 characters."
  (interactive)
  (ia-writer-adjust-width 2))

(defun ia-writer-decrease-width ()
  "Narrow the text column by 2 characters."
  (interactive)
  (ia-writer-adjust-width -2))

;;;; Stats and mode line

(defvar-local ia-writer--words 0)
(defvar-local ia-writer--words-tick -1)
(defvar-local ia-writer--region-cache nil)
(defvar-local ia-writer-goal nil "Word goal for this buffer, or nil.")

(defun ia-writer--fmt (n)
  "Format integer N with thousands separators."
  (let ((s (number-to-string n)))
    (while (string-match "\\([0-9]\\)\\([0-9]\\{3\\}\\)\\(,\\|$\\)" s)
      (setq s (replace-match "\\1,\\2\\3" t nil s)))
    s))

(defun ia-writer--update-stats ()
  "Recount words in the current buffer if it changed."
  (when (and ia-writer-mode (/= ia-writer--words-tick (buffer-modified-tick)))
    (setq ia-writer--words (count-words (point-min) (point-max))
          ia-writer--words-tick (buffer-modified-tick))
    (force-mode-line-update)))

(defun ia-writer--region-words ()
  "Word count of the active region (cached)."
  (let ((key (list (region-beginning) (region-end) (buffer-modified-tick))))
    (unless (equal key (car ia-writer--region-cache))
      (setq ia-writer--region-cache
            (cons key (count-words (region-beginning) (region-end)))))
    (cdr ia-writer--region-cache)))

(defun ia-writer--ml-left ()
  "Left part of the mode line: indent, name, modified dot."
  (let* ((lm (or (car (window-margins)) 0))
         (scale (/ (float (window-font-width)) (frame-char-width))))
    (concat (ia-writer--spaces (+ lm (round (* ia-writer-heading-outdent scale))))
            (buffer-name)
            (if (and buffer-file-name (buffer-modified-p)) " •" ""))))

(defun ia-writer--ml-right ()
  "Right part of the mode line: selection-aware word count."
  (let ((rm (or (cdr (window-margins)) 0))
        (total (ia-writer--fmt ia-writer--words)))
    (concat
     (cond ((and (mode-line-window-selected-p) (use-region-p))
            (format "%s / %s words" (ia-writer--fmt (ia-writer--region-words)) total))
           (ia-writer-goal (format "%s / %s words" total (ia-writer--fmt ia-writer-goal)))
           (t (format "%s words" total)))
     (ia-writer--spaces (+ rm 1)))))

(defvar ia-writer--mode-line-format
  '((:eval (ia-writer--ml-left))
    mode-line-format-right-align
    (:eval (ia-writer--ml-right))))
(put 'ia-writer--mode-line-format 'risky-local-variable t)

(defun ia-writer-toggle-mode-line ()
  "Toggle between the writer mode line and your usual one."
  (interactive)
  (setq-local mode-line-format
              (if (eq mode-line-format ia-writer--mode-line-format)
                  (default-value 'mode-line-format)
                ia-writer--mode-line-format))
  (force-mode-line-update))

(defun ia-writer--count-sentences (beg end)
  "Approximate number of sentences between BEG and END."
  (how-many "[[:alnum:]][^.!?\n]*\\(?:[.!?]+\\|\n\n\\|\\'\\)" beg end))

(defun ia-writer-stats ()
  "Show detailed stats for the buffer or the active region."
  (interactive)
  (let* ((r (use-region-p))
         (b (if r (region-beginning) (point-min)))
         (e (if r (region-end) (point-max)))
         (words (count-words b e))
         (paras (save-restriction
                  (narrow-to-region b e)
                  (how-many "\\(?:\\`\\|\n[ \t]*\n\\)[ \t]*[^ \t\n]" (point-min) (point-max))))
         (mins (/ words (float ia-writer-wpm))))
    (message "%s%s words · %s characters · %s sentences · %s paragraphs · %s read%s"
             (if r "Selection: " "")
             (ia-writer--fmt words) (ia-writer--fmt (- e b))
             (ia-writer--fmt (ia-writer--count-sentences b e))
             (ia-writer--fmt paras)
             (if (< mins 1) "<1 min" (format "%d min" (round mins)))
             (if ia-writer-goal
                 (format " · goal %d%%" (round (* 100.0 (/ (float words) ia-writer-goal))))
               ""))))

(defun ia-writer-set-goal (n)
  "Set a word goal N for this buffer (0 clears it)."
  (interactive (list (read-number "Word goal (0 to clear): " (or ia-writer-goal 1000))))
  (setq ia-writer-goal (and (> n 0) n))
  (force-mode-line-update))

;; Fading mode line

(defvar-local ia-writer--fade-cookies nil)
(defvar ia-writer--faded-buffers nil)

(defun ia-writer--fade ()
  "Fade the mode line while typing."
  (when (and ia-writer-fade-mode-line (not ia-writer--fade-cookies))
    (let ((c (plist-get ia-writer--colors :fade)))
      (setq ia-writer--fade-cookies
            (mapcar (lambda (f) (face-remap-add-relative f :foreground c))
                    '(mode-line mode-line-active mode-line-inactive)))
      (push (current-buffer) ia-writer--faded-buffers))))

(defun ia-writer--unfade-all ()
  "Restore all faded mode lines."
  (dolist (b ia-writer--faded-buffers)
    (when (buffer-live-p b)
      (with-current-buffer b
        (mapc #'face-remap-remove-relative ia-writer--fade-cookies)
        (setq ia-writer--fade-cookies nil)
        (force-mode-line-update))))
  (setq ia-writer--faded-buffers nil))

;;;; Focus mode and typewriter

(defcustom ia-writer-focus-scopes '(sentence paragraph section)
  "Focus scopes that `ia-writer-focus-cycle' steps through, after off.
`section' is the current heading and everything under it, up to the
next heading of the same or a higher level (Org stars or Markdown #s)."
  :type '(repeat (choice (const sentence) (const paragraph) (const section))))

(defvar-local ia-writer-focus nil
  "Focus scope: nil, `sentence', `paragraph' or `section'.")
(defvar-local ia-writer--focus-ovs nil)
(defvar-local ia-writer--focus-paused nil)
(declare-function org-element-at-point "org-element")
(declare-function org-element-type "org-element")
(declare-function org-element-property "org-element")

(defun ia-writer--org-paragraph-bounds ()
  "Bounds of the Org element (paragraph, item, block, headline) at point."
  (save-excursion
    (let* ((pos (point))
           (el (ignore-errors (org-element-at-point)))
           (parent (and el (org-element-property :parent el))))
      (if (not el)
          (cons (line-beginning-position) (line-end-position))
        (when (and (eq (org-element-type el) 'paragraph)
                   parent (eq (org-element-type parent) 'item))
          (setq el parent))
        (let* ((type (org-element-type el))
               (beg (progn (goto-char (org-element-property :begin el))
                           (line-beginning-position)))
               (end (if (eq type 'headline)
                        (line-end-position)
                      (goto-char (org-element-property :end el))
                      (skip-chars-backward " \t\n")
                      (point))))
          (cons (min beg pos) (max end pos)))))))

(defun ia-writer--paragraph-bounds ()
  "Bounds (BEG . END) of the paragraph at point."
  (if (derived-mode-p 'org-mode)
      (ia-writer--org-paragraph-bounds)
    (save-excursion
      (let ((pos (point)) beg end)
        (forward-paragraph)
        (skip-chars-backward " \t\n")
        (setq end (point))
        (backward-paragraph)
        (skip-chars-forward " \t\n")
        (setq beg (point))
        (cons (min beg pos) (max end pos))))))

(defun ia-writer--sentence-bounds ()
  "Bounds (BEG . END) of the sentence at point, clamped to the paragraph."
  (let ((pos (point))
        (para (ia-writer--paragraph-bounds))
        beg end)
    (save-excursion
      (save-restriction
        (narrow-to-region (car para) (cdr para))
        (goto-char pos)
        (setq end (progn (ignore-errors (forward-sentence)) (point)))
        (setq beg (progn (ignore-errors (backward-sentence)) (point)))
        (when (> beg pos)
          (goto-char pos)
          (setq beg (progn (ignore-errors (backward-sentence)) (point))
                end pos))))
    (cons beg end)))

(declare-function markdown-code-block-at-pos "markdown-mode")

(defun ia-writer--heading-level ()
  "Level of the heading on the current line (stars or #s), or nil."
  (save-excursion
    (forward-line 0)
    (if (derived-mode-p 'org-mode)
        (and (looking-at "\\(\\*+\\)[ \t]")
             (- (match-end 1) (match-beginning 1)))
      (and (looking-at "\\(#+\\)\\(?:[ \t]\\|$\\)")
           (not (and (fboundp 'markdown-code-block-at-pos)
                     (markdown-code-block-at-pos (point))))
           (- (match-end 1) (match-beginning 1))))))

(defun ia-writer--section-bounds ()
  "Bounds (BEG . END) of the section at point.
The section starts at the nearest heading at or above point and ends
before the next heading of the same or a higher level, so it includes
subheadings.  Text before the first heading is its own section."
  (save-excursion
    (let ((pos (point))
          (re (if (derived-mode-p 'org-mode) "^\\*+[ \t]" "^#+"))
          level beg end)
      (forward-line 0)
      (unless (setq level (ia-writer--heading-level))
        (while (and (re-search-backward re nil t)
                    (not (setq level (ia-writer--heading-level))))))
      (setq beg (if level (line-beginning-position) (point-min)))
      (goto-char beg)
      (forward-line 1)
      (setq end (point-max))
      (catch 'done
        (while (re-search-forward re nil t)
          (let ((l (ia-writer--heading-level)))
            (when (and l (or (null level) (<= l level)))
              (setq end (line-beginning-position))
              (throw 'done nil)))))
      (goto-char end)
      (skip-chars-backward " \t\n" beg)
      (cons (min beg pos) (max (point) pos)))))

(defun ia-writer--focus-update ()
  "Move the dimming overlays around the current focus unit."
  (if (not ia-writer-focus)
      (mapc #'delete-overlay ia-writer--focus-ovs)
    (let ((b (pcase ia-writer-focus
               ('sentence (ia-writer--sentence-bounds))
               ('section (ia-writer--section-bounds))
               (_ (ia-writer--paragraph-bounds)))))
      (unless (and ia-writer--focus-ovs (overlay-buffer (car ia-writer--focus-ovs)))
        (setq ia-writer--focus-ovs (list (make-overlay 1 1) (make-overlay 1 1)))
        (dolist (o ia-writer--focus-ovs)
          (overlay-put o 'face 'ia-writer-focus-dim)
          (overlay-put o 'priority 100)))
      (move-overlay (car ia-writer--focus-ovs) (point-min) (car b))
      (move-overlay (cadr ia-writer--focus-ovs) (cdr b) (point-max)))))

(defun ia-writer-focus-set (scope)
  "Set the focus SCOPE: nil (off), `sentence', `paragraph' or `section'.
Interactively, choose it from a list."
  (interactive
   (list (intern (completing-read
                  "Focus: " '("off" "sentence" "paragraph" "section") nil t))))
  (setq ia-writer-focus (if (eq scope 'off) nil scope))
  ;; Pause spell checking while focusing (like the original Focus Mode).
  (if ia-writer-focus
      (dolist (m ia-writer-focus-pause-modes)
        (when (and (boundp m) (symbol-value m))
          (funcall m -1)
          (push m ia-writer--focus-paused)))
    (dolist (m ia-writer--focus-paused) (funcall m 1))
    (setq ia-writer--focus-paused nil))
  (ia-writer--focus-update)
  (message "Focus: %s" (or ia-writer-focus "off")))

(defun ia-writer-focus-cycle ()
  "Cycle focus: off, then each of `ia-writer-focus-scopes', then off."
  (interactive)
  (ia-writer-focus-set
   (if ia-writer-focus
       (cadr (memq ia-writer-focus ia-writer-focus-scopes))
     (car ia-writer-focus-scopes))))

(defvar-local ia-writer--tw-last nil)

(defun ia-writer--typewriter ()
  "Keep the cursor line vertically centred."
  (when (and (eq (current-buffer) (window-buffer))
             (not (use-region-p))
             (not (memq this-command '(mouse-set-point mouse-drag-region))))
    (let ((key (save-excursion (vertical-motion 0) (point))))
      (unless (eql key ia-writer--tw-last)
        (setq ia-writer--tw-last key)
        (recenter nil)))))

(define-minor-mode ia-writer-typewriter-mode
  "Keep the cursor line vertically centred, like a typewriter."
  :lighter nil
  (setq ia-writer--tw-last nil)
  (if ia-writer-typewriter-mode
      (progn (add-hook 'post-command-hook #'ia-writer--typewriter nil t)
             (recenter nil))
    (remove-hook 'post-command-hook #'ia-writer--typewriter t)))

;;;; Style check

(defconst ia-writer-style-fillers
  '("actually" "absolutely" "basically" "pretty much" "sort of" "kind of"
    "really" "very" "just" "quite" "rather" "somewhat" "simply" "literally"
    "totally" "completely" "definitely" "certainly" "probably" "practically"
    "virtually" "essentially" "generally" "honestly" "obviously" "clearly"
    "seriously" "truly" "fairly" "extremely" "incredibly" "a bit" "a little"
    "a lot" "in order to" "needless to say" "it goes without saying"
    "for all intents and purposes" "at the end of the day" "as a matter of fact"
    "in my opinion" "i think that" "i believe that" "i feel that"
    "the fact that" "due to the fact that" "in terms of" "with regard to"
    "with respect to" "at this point in time" "for the most part" "more or less"
    "so to speak" "you know" "i mean" "anyway" "anyhow" "overall"
    "somehow" "stuff" "things like that" "and so on" "per se" "various"
    "nearly" "mostly" "largely" "begin to" "start to" "tend to" "seem to")
  "Filler words and phrases.")

(defconst ia-writer-style-redundancies
  '("absolutely essential" "absolutely certain" "added bonus" "advance planning"
    "advance warning" "all-time record" "basic fundamentals" "basic necessities"
    "close proximity" "combine together" "completely eliminate" "completely finished"
    "consensus of opinion" "current trend" "end result" "exact same" "fall down"
    "final outcome" "free gift" "future plans" "past history" "past experience"
    "join together" "merge together" "mix together" "connect together"
    "repeat again" "revert back" "return back" "refer back" "reply back"
    "new innovation" "unexpected surprise" "true fact" "unintended mistake"
    "each and every" "first and foremost" "over and done with" "plan ahead"
    "postpone until later" "may possibly" "might possibly" "still remains"
    "sum total" "ten different" "twelve noon" "twelve midnight" "visible to the eye"
    "whether or not" "general consensus" "brief summary" "empty space"
    "final conclusion" "joint collaboration" "major breakthrough" "personal opinion"
    "shrug your shoulders" "nod your head" "circle around" "collaborate together"
    "continue on" "cooperate together" "estimated at about" "foreign imports"
    "introduce a new" "lift up" "raise up" "rise up" "sink down" "climb up"
    "very unique" "completely unanimous" "ATM machine" "PIN number" "reason why"
    "time period" "usual custom" "various different" "safe haven" "small in size")
  "Redundant phrases.")

(defconst ia-writer-style-cliches
  '("against all odds" "at the end of the day" "avoid like the plague"
    "back to square one" "back to the drawing board" "beat around the bush"
    "best thing since sliced bread" "bite the bullet" "brass tacks"
    "by the same token" "calm before the storm" "cutting edge" "cut to the chase"
    "every cloud has a silver lining" "few and far between" "game changer"
    "hit the ground running" "in the nick of time" "it is what it is"
    "last but not least" "low-hanging fruit" "long and short of it"
    "move the needle" "needle in a haystack" "only time will tell"
    "outside the box" "think outside the box" "paradigm shift"
    "push the envelope" "read between the lines" "since the dawn of time"
    "the elephant in the room" "the whole nine yards" "tip of the iceberg"
    "touch base" "win-win" "at the drop of a hat" "better late than never"
    "crystal clear" "dead as a doornail" "easier said than done"
    "fit as a fiddle" "head over heels" "in this day and age"
    "light at the end of the tunnel" "par for the course" "plenty of fish in the sea"
    "quiet as a mouse" "raining cats and dogs" "scared to death"
    "slowly but surely" "take it with a grain of salt" "the bottom line"
    "time will tell" "under the weather" "when all is said and done"
    "writing on the wall" "a perfect storm" "deep dive" "circle back"
    "level playing field" "moving forward" "going forward" "at long last"
    "all walks of life" "busy as a bee" "a blessing in disguise" "on the same page")
  "Clichés.")

(defvar ia-writer--style-re nil "Cached style regexp.")

(defun ia-writer--style-regexp ()
  "Combined regexp for the active style categories."
  (or ia-writer--style-re
      (setq ia-writer--style-re
            (let (words res)
              (dolist (cat ia-writer-style-categories)
                (setq words (append words (symbol-value
                                           (intern (format "ia-writer-style-%s" cat))))))
              (dolist (p ia-writer-style-custom-patterns)
                (if (stringp p) (push p words) (push (cdr p) res)))
              (concat "\\b\\(?:"
                      (mapconcat #'identity
                                 (delq nil (cons (and words (regexp-opt words)) res))
                                 "\\|")
                      "\\)\\b")))))

(defun ia-writer--style-search (bound &optional backward)
  "Search for the next style hit up to BOUND (BACKWARD if non-nil)."
  (let ((case-fold-search t) (re (ia-writer--style-regexp)) found)
    (while (and (not found)
                (if backward (re-search-backward re bound t) (re-search-forward re bound t)))
      (unless (or (member (downcase (match-string 0)) ia-writer-style-exceptions)
                  (save-match-data (ia-writer--in-code-p (match-beginning 0))))
        (setq found t)))
    found))

(defun ia-writer--style-matcher (limit)
  "Font-lock matcher for style hits up to LIMIT."
  (ia-writer--style-search limit))

(defconst ia-writer--style-keywords
  '((ia-writer--style-matcher (0 'ia-writer-style prepend))))

(define-minor-mode ia-writer-style-check-mode
  "Strike through fillers, redundancies and clichés (nothing is deleted)."
  :lighter nil
  (setq ia-writer--style-re nil)
  (if ia-writer-style-check-mode
      (font-lock-add-keywords nil ia-writer--style-keywords 'append)
    (font-lock-remove-keywords nil ia-writer--style-keywords))
  (font-lock-flush))

(defun ia-writer-style-next (&optional backward)
  "Select the next style hit (previous if BACKWARD), ready for \\[kill-region]."
  (interactive)
  (let ((start (if (and backward (use-region-p)) (region-beginning) (point))))
    (goto-char start)
    (if (not (ia-writer--style-search nil backward))
        (progn (goto-char start) (message "No more style issues"))
      (let ((b (match-beginning 0)) (e (match-end 0)))
        (if backward
            (progn (goto-char b) (push-mark e t t))
          (goto-char e) (push-mark b t t))
        (setq deactivate-mark nil)))))

(defun ia-writer-style-previous ()
  "Select the previous style hit."
  (interactive)
  (ia-writer-style-next t))

;;;; Parts of speech

(defun ia-writer--table (words)
  "Hash table (set) of WORDS."
  (let ((h (make-hash-table :test #'equal)))
    (dolist (w words h) (puthash w t h))))

(defun ia-writer--verb-forms (verbs)
  "Expand VERBS with regular inflections."
  (cl-loop for v in verbs
           for stem = (if (string-suffix-p "e" v) (substring v 0 -1) v)
           append (list v (concat v "s") (concat v "es") (concat v "d")
                        (concat stem "ed") (concat stem "ing"))))

(defconst ia-writer--h-conj
  (ia-writer--table
   '("and" "but" "or" "nor" "for" "yet" "so" "although" "though" "because"
     "since" "unless" "until" "while" "whereas" "whether" "if" "once" "than"
     "that" "when" "whenever" "where" "wherever" "after" "before" "lest"
     "however" "therefore" "thus" "hence" "moreover" "furthermore" "otherwise"
     "meanwhile" "nevertheless" "nonetheless" "also" "either" "neither" "both")))

(defconst ia-writer--h-verb
  (ia-writer--table
   (append
    '("is" "am" "are" "was" "were" "be" "been" "being" "has" "have" "had"
      "having" "do" "does" "did" "done" "doing" "can" "could" "will" "would"
      "shall" "should" "may" "might" "must" "went" "gone" "said" "made" "took"
      "taken" "came" "saw" "seen" "knew" "known" "got" "gotten" "gave" "given"
      "found" "thought" "told" "became" "left" "felt" "brought" "began" "begun"
      "kept" "held" "wrote" "written" "stood" "heard" "meant" "met" "ran" "paid"
      "sat" "spoke" "spoken" "lay" "led" "grew" "grown" "lost" "fell" "fallen"
      "sent" "built" "understood" "drew" "drawn" "broke" "broken" "spent" "rose"
      "drove" "driven" "bought" "wore" "worn" "chose" "chosen" "ate" "eaten"
      "flew" "forgot" "forgotten" "hid" "hidden" "shook" "slept" "sang" "swam"
      "taught" "threw" "thrown" "woke" "won" "fought" "caught" "sought")
    (ia-writer--verb-forms
     '("go" "say" "make" "take" "come" "see" "know" "get" "give" "find" "think"
       "tell" "become" "leave" "feel" "bring" "begin" "keep" "hold" "write"
       "stand" "hear" "let" "mean" "set" "meet" "run" "pay" "sit" "speak" "lie"
       "lead" "read" "grow" "lose" "fall" "send" "build" "understand" "draw"
       "break" "spend" "cut" "rise" "drive" "buy" "wear" "choose" "want" "look"
       "use" "work" "call" "try" "ask" "need" "seem" "help" "talk" "turn" "start"
       "show" "play" "move" "like" "live" "believe" "happen" "provide" "include"
       "continue" "change" "follow" "stop" "create" "open" "walk" "offer"
       "remember" "love" "consider" "appear" "wait" "serve" "die" "expect"
       "stay" "reach" "kill" "remain" "suggest" "raise" "pass" "sell" "require"
       "report" "decide" "pull" "return" "explain" "hope" "develop" "carry"
       "jump" "attack" "allow" "add" "learn" "watch" "plan" "fight" "laugh"
       "cry" "smile" "accomplish" "inspire" "evolve" "write" "edit" "focus"
       "rethink" "cause" "describe" "imagine" "notice" "realize" "wonder"
       "agree" "argue" "claim" "prove" "reduce" "produce" "improve" "remove"
       "receive" "answer" "close" "fill" "hit" "push" "tire" "rest" "type")))))

(defconst ia-writer--h-adv
  (ia-writer--table
   '("very" "too" "quite" "rather" "almost" "always" "never" "often" "sometimes"
     "soon" "now" "then" "here" "there" "still" "already" "even" "ever" "again"
     "just" "only" "perhaps" "maybe" "well" "fast" "hard" "late" "away" "back"
     "together" "instead" "indeed" "anyway" "somewhat" "seldom" "forever"
     "today" "tomorrow" "yesterday" "everywhere" "somewhere" "nowhere" "much")))

(defconst ia-writer--h-adj
  (ia-writer--table
   '("good" "new" "first" "last" "long" "great" "little" "own" "other" "old"
     "right" "big" "high" "different" "small" "large" "next" "early" "young"
     "important" "few" "public" "bad" "same" "able" "best" "better" "sure"
     "free" "full" "true" "whole" "clear" "real" "hot" "cold" "warm" "cool"
     "nice" "fine" "happy" "sad" "easy" "hard" "strong" "weak" "low" "short"
     "simple" "quick" "slow" "dark" "light" "deep" "wide" "red" "blue" "green"
     "black" "white" "brown" "yellow" "gray" "grey" "pink" "purple" "orange"
     "lazy" "tired" "busy" "quiet" "loud" "calm" "raw" "rich" "poor" "bright"
     "pretty" "ugly" "lovely" "friendly" "lonely" "silly" "holy" "elegant"
     "beautiful" "wonderful" "terrible" "horrible" "awful" "certain" "main"
     "general" "special" "major" "minor" "final" "personal" "single" "basic"
     "common" "huge" "tiny" "proper" "obvious" "perfect" "honest" "sharp"
     "soft" "heavy" "empty" "fresh" "safe" "wrong" "ready" "dear" "wild"
     "unique" "modern" "classic" "plain" "fancy" "smart" "intelligent"
     "difficult" "possible" "impossible" "necessary" "available" "likely")))

(defconst ia-writer--h-det
  (ia-writer--table
   '("the" "a" "an" "this" "that" "these" "those" "my" "your" "his" "her"
     "its" "our" "their" "every" "each" "some" "any" "no")))

(defconst ia-writer--h-stop
  (ia-writer--table
   '("family" "only" "reply" "apply" "supply" "july" "italy" "ally" "belly"
     "bully" "jelly" "rely" "fly" "lily" "of" "to" "in" "on" "at" "by" "with"
     "from" "it" "he" "she" "they" "we" "you" "i" "me" "him" "them" "us"
     "not" "as" "what" "which" "who" "whom" "whose" "one" "more" "most")))

(defun ia-writer--heuristic-class (w prev)
  "Heuristic part of speech of lower-case word W after word PREV."
  (cond
   ((gethash w ia-writer--h-stop) nil)
   ((gethash w ia-writer--h-conj) 'conj)
   ((gethash w ia-writer--h-adj) 'adj)
   ((gethash w ia-writer--h-adv) 'adv)
   ((gethash w ia-writer--h-verb) 'verb)
   ((gethash w ia-writer--h-det) nil)
   ((and (> (length w) 4) (string-suffix-p "ly" w)) 'adv)
   ((and (>= (length w) 6)
         (string-match-p "\\(?:ous\\|ful\\|ive\\|able\\|ible\\|less\\|ic\\|ish\\)\\'" w))
    'adj)
   ((and (>= (length w) 5)
         (string-match-p "\\(?:tion\\|sion\\|ment\\|ness\\|ity\\|ism\\|ship\\|ance\\|ence\\|hood\\)s?\\'" w))
    'noun)
   ((and prev (gethash prev ia-writer--h-det)) 'noun)))

(defun ia-writer--heuristic-tags (text)
  "Tag TEXT with the heuristic tagger; same format as ia-pos.py."
  (let ((case-fold-search nil) (start 0) prev tags)
    (while (string-match "[[:alpha:]][[:alpha:]']*" text start)
      (let* ((b (match-beginning 0)) (e (match-end 0))
             (w (downcase (match-string 0 text)))
             (cls (ia-writer--heuristic-class w prev)))
        (when cls (push (list b e (symbol-name cls)) tags))
        (setq prev w start e)))
    (nreverse tags)))

;; spaCy process

(defvar ia-writer--pos-proc nil)
(defvar ia-writer--pos-ready nil)
(defvar ia-writer--pos-queue nil)
(defvar ia-writer--pos-pending (make-hash-table))
(defvar ia-writer--pos-id 0)
(defvar ia-writer--pos-failed nil)
(defvar ia-writer--pos-acc "")
(defvar-local ia-writer-pos-mode nil)

(defun ia-writer--pos-use-spacy-p ()
  "Non-nil if the spaCy backend should be used."
  (and (not ia-writer--pos-failed)
       (memq ia-writer-pos-backend '(auto spacy))
       (executable-find "uv")
       (file-exists-p ia-writer-pos-script)))

(defun ia-writer--pos-start ()
  "Start the spaCy helper process if needed."
  (unless (process-live-p ia-writer--pos-proc)
    (setq ia-writer--pos-ready nil ia-writer--pos-acc "" ia-writer--pos-queue nil)
    (clrhash ia-writer--pos-pending)
    (message "ia-writer: starting spaCy tagger (first run downloads ~50 MB)…")
    (setq ia-writer--pos-proc
          (make-process
           :name "ia-pos"
           :command (list "uv" "run" "--quiet" "--script" ia-writer-pos-script)
           :connection-type 'pipe
           :coding 'utf-8
           :noquery t
           :stderr (get-buffer-create " *ia-pos-stderr*")
           :filter #'ia-writer--pos-filter
           :sentinel #'ia-writer--pos-sentinel))))

(defun ia-writer--pos-sentinel (proc _event)
  "Fall back to the heuristic tagger if PROC dies."
  (unless (process-live-p proc)
    (setq ia-writer--pos-failed t ia-writer--pos-ready nil ia-writer--pos-queue nil)
    (clrhash ia-writer--pos-pending)
    (message "ia-writer: spaCy tagger stopped; using heuristic tagger (see buffer \" *ia-pos-stderr*\")")))

(defun ia-writer--pos-filter (_proc out)
  "Accumulate OUT and handle complete JSON lines."
  (setq ia-writer--pos-acc (concat ia-writer--pos-acc out))
  (let (i)
    (while (setq i (string-search "\n" ia-writer--pos-acc))
      (let ((line (substring ia-writer--pos-acc 0 i)))
        (setq ia-writer--pos-acc (substring ia-writer--pos-acc (1+ i)))
        (condition-case nil
            (ia-writer--pos-handle
             (json-parse-string line :object-type 'plist :array-type 'list))
          (error nil))))))

(defun ia-writer--pos-handle (msg)
  "Handle a decoded helper message MSG."
  (cond
   ((eq (plist-get msg :ready) t)
    (setq ia-writer--pos-ready t)
    (message "ia-writer: spaCy tagger ready")
    (dolist (s (nreverse ia-writer--pos-queue))
      (process-send-string ia-writer--pos-proc s))
    (setq ia-writer--pos-queue nil))
   ((plist-get msg :id)
    (let ((req (gethash (plist-get msg :id) ia-writer--pos-pending)))
      (remhash (plist-get msg :id) ia-writer--pos-pending)
      (when (and req (plist-member msg :tags))
        (apply #'ia-writer--pos-apply (append req (list (plist-get msg :tags)))))))))

(defun ia-writer--pos-face (cls)
  "Face for POS class CLS, or nil if disabled."
  (and (memq cls ia-writer-pos-classes) (intern (format "ia-writer-pos-%s" cls))))

(defun ia-writer--pos-clear (beg end)
  "Remove POS overlays between BEG and END."
  (remove-overlays beg end 'ia-pos t))

(defun ia-writer--pos-apply (buf beg end text tags)
  "Apply TAGS for TEXT (from BEG to END in BUF) if the text is unchanged."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (when (and ia-writer-pos-mode (<= end (point-max))
                 (string= text (buffer-substring-no-properties beg end)))
        (ia-writer--pos-clear beg end)
        (dolist (tg tags)
          (unless (ia-writer--in-code-p (+ beg (nth 0 tg)))
            (let* ((cls (intern (nth 2 tg)))
                   (o (make-overlay (+ beg (nth 0 tg)) (+ beg (nth 1 tg)) nil t nil)))
              (overlay-put o 'ia-pos t)
              (overlay-put o 'ia-pos-class cls)
              (overlay-put o 'priority 10)
              (overlay-put o 'evaporate t)
              (overlay-put o 'face (ia-writer--pos-face cls)))))
        (with-silent-modifications
          (put-text-property beg end 'ia-pos-done t))))))

(defun ia-writer--pos-pending-p (buf beg)
  "Non-nil if a request for BUF at BEG is in flight."
  (catch 'found
    (maphash (lambda (_ v) (when (and (eq (nth 0 v) buf) (= (nth 1 v) beg))
                             (throw 'found t)))
             ia-writer--pos-pending)
    nil))

(defun ia-writer--pos-request (beg end)
  "Tag the paragraph from BEG to END."
  (let ((text (buffer-substring-no-properties beg end)))
    (if (not (ia-writer--pos-use-spacy-p))
        (ia-writer--pos-apply (current-buffer) beg end text (ia-writer--heuristic-tags text))
      (ia-writer--pos-start)
      (let* ((id (cl-incf ia-writer--pos-id))
             (json (json-serialize (list :id id :text text)))
             (line (concat (if (multibyte-string-p json) json
                             (decode-coding-string json 'utf-8))
                           "\n")))
        (puthash id (list (current-buffer) beg end text) ia-writer--pos-pending)
        (if ia-writer--pos-ready
            (process-send-string ia-writer--pos-proc line)
          (push line ia-writer--pos-queue))))))

(defun ia-writer--para-start ()
  "Start of the blank-line separated paragraph at point."
  (save-excursion
    (if (re-search-backward "\n[ \t]*\n" nil t) (match-end 0) (point-min))))

(defun ia-writer--para-end ()
  "End of the blank-line separated paragraph at point."
  (save-excursion
    (if (re-search-forward "\n[ \t]*\n" nil t) (match-beginning 0) (point-max))))

(defun ia-writer--code-para-p (beg)
  "Non-nil if the paragraph at BEG looks like code."
  (save-excursion
    (goto-char beg)
    (or (looking-at "\\(?:```\\|~~~\\|    \\|\t\\|#\\+\\(?:begin\\|BEGIN\\)\\)")
        (ia-writer--in-code-p beg))))

(defun ia-writer--pos-tag-range (start end)
  "Request tags for untagged paragraphs between START and END."
  (save-excursion
    (goto-char start)
    (goto-char (ia-writer--para-start))
    (while (< (point) end)
      (skip-chars-forward " \t\n")
      (let ((pb (point)) (pe (ia-writer--para-end)))
        (when (and (< pb pe)
                   (not (get-text-property pb 'ia-pos-done))
                   (not (ia-writer--pos-pending-p (current-buffer) pb))
                   (not (ia-writer--code-para-p pb)))
          (ia-writer--pos-request pb pe))
        (goto-char (if (> pe pb) pe end))))))

(defun ia-writer--pos-tick ()
  "Idle timer: tag visible paragraphs in POS-enabled windows."
  (dolist (f (frame-list))
    (dolist (w (window-list f 'nomini))
      (with-current-buffer (window-buffer w)
        (when ia-writer-pos-mode
          (ia-writer--pos-tag-range (window-start w) (window-end w t)))))))

(defun ia-writer--pos-after-change (beg end _len)
  "Invalidate POS tags of the paragraph(s) between BEG and END."
  (save-excursion
    (let ((b (progn (goto-char beg) (ia-writer--para-start)))
          (e (progn (goto-char end) (ia-writer--para-end))))
      (ia-writer--pos-clear b e)
      (with-silent-modifications
        (remove-text-properties b e '(ia-pos-done nil))))))

(define-minor-mode ia-writer-pos-mode
  "Colour adjectives, nouns, adverbs, verbs and conjunctions."
  :lighter nil
  (if ia-writer-pos-mode
      (progn
        (add-hook 'after-change-functions #'ia-writer--pos-after-change nil t)
        (ia-writer--ensure-timers)
        (dolist (w (get-buffer-window-list nil nil t))
          (ia-writer--pos-tag-range (window-start w) (window-end w t))))
    (remove-hook 'after-change-functions #'ia-writer--pos-after-change t)
    (ia-writer--pos-clear (point-min) (point-max))
    (with-silent-modifications
      (remove-text-properties (point-min) (point-max) '(ia-pos-done nil)))))

(defun ia-writer-pos-toggle-class ()
  "Choose which parts of speech are highlighted."
  (interactive)
  (let ((sel (completing-read-multiple
              "POS classes (comma-separated): " '("adj" "noun" "adv" "verb" "conj") nil t
              (mapconcat #'symbol-name ia-writer-pos-classes ","))))
    (setq ia-writer-pos-classes (mapcar #'intern sel))
    (dolist (b (buffer-list))
      (with-current-buffer b
        (when ia-writer-pos-mode
          (dolist (o (overlays-in (point-min) (point-max)))
            (when (overlay-get o 'ia-pos)
              (overlay-put o 'face (ia-writer--pos-face (overlay-get o 'ia-pos-class))))))))))

;;;; Smart return

(declare-function org-at-item-p "org-list")
(declare-function org-at-item-checkbox-p "org-list")
(declare-function org-insert-item "org-list")
(declare-function markdown-insert-list-item "markdown-mode")

(defun ia-writer--fallback-return ()
  "Run whatever RET is bound to without `ia-writer-mode-map'."
  (let ((cmd (let ((ia-writer-mode nil)) (key-binding (kbd "RET")))))
    (setq this-command (or cmd #'newline))
    (call-interactively this-command)))

(defun ia-writer-return ()
  "Continue lists and quotes on RET; end them on an empty item.
Anything else falls through to the normal RET binding."
  (interactive)
  (let ((org (derived-mode-p 'org-mode))
        (md (derived-mode-p 'markdown-mode)))
    (cond
     ((save-excursion
        (beginning-of-line)
        (and (or org md)
             (not (and org (looking-at "\\*")))
             (or (looking-at "[ \t]*\\(?:[-+*]\\|[0-9]+[.)]\\)\\(?: \\[[ xX]\\]\\)?[ \t]*$")
                 (and md (looking-at "[ \t]*>[ \t]*$")))))
      (delete-region (line-beginning-position) (line-end-position))
      (newline))
     ((and org (eolp) (org-at-item-p))
      (org-insert-item (org-at-item-checkbox-p)))
     ((and md (eolp) (save-excursion (beginning-of-line) (looking-at ia-writer--item-re)))
      (markdown-insert-list-item 1))
     ((and md (eolp) (save-excursion (beginning-of-line) (looking-at "[ \t]*>+ ?")))
      (let ((p (match-string 0))) (newline) (insert p)))
     (t (ia-writer--fallback-return)))))

(defun ia-writer-hard-break ()
  "Insert a Markdown hard line break."
  (interactive)
  (insert "  ")
  (newline))

;;;; Preview and export

(declare-function markdown-live-preview-mode "markdown-mode")
(declare-function eww-open-file "eww")
(declare-function org-export-as "ox")
(declare-function org-export-dispatch "ox")

(defun ia-writer--org-preview-file ()
  "Temp HTML file used for Org preview of the current buffer."
  (expand-file-name (format "ia-writer-%s.html" (md5 (buffer-name))) temporary-file-directory))

(defun ia-writer--org-preview-render ()
  "Export the Org buffer to HTML and show it in eww."
  (require 'ox-html)
  (require 'eww)
  (let ((file (ia-writer--org-preview-file))
        (html (org-export-as 'html nil nil nil)))
    (with-temp-file file (insert html))
    (let ((win (display-buffer (get-buffer-create "*eww*")
                               '(display-buffer-in-side-window
                                 (side . right) (window-width . 0.45)))))
      (with-selected-window win (eww-open-file file)))))

(defun ia-writer--org-preview-refresh ()
  "Refresh Org preview after save if it is visible."
  (when (get-buffer-window "*eww*" t)
    (save-selected-window (ia-writer--org-preview-render))))

(defun ia-writer-preview ()
  "Preview the document inside Emacs (eww)."
  (interactive)
  (cond
   ((derived-mode-p 'markdown-mode)
    (unless buffer-file-name (user-error "Save the buffer to a file first (C-x C-w)"))
    (markdown-live-preview-mode 'toggle))
   ((derived-mode-p 'org-mode)
    (add-hook 'after-save-hook #'ia-writer--org-preview-refresh nil t)
    (save-selected-window (ia-writer--org-preview-render)))
   (t (user-error "Preview works in Markdown and Org buffers"))))

(defun ia-writer-export ()
  "Export: pandoc for Markdown, the export dispatcher for Org."
  (interactive)
  (cond
   ((derived-mode-p 'org-mode) (org-export-dispatch))
   ((derived-mode-p 'markdown-mode)
    (unless buffer-file-name (user-error "Save the buffer to a file first (C-x C-w)"))
    (save-buffer)
    (let* ((ext (completing-read "Export to: " '("html" "docx" "odt" "pdf") nil t))
           (out (concat (file-name-sans-extension buffer-file-name) "." ext)))
      (if (zerop (call-process "pandoc" nil "*ia-writer-export*" nil
                               "-s" "-f" "markdown+mark" buffer-file-name "-o" out))
          (message "Exported %s" out)
        (pop-to-buffer "*ia-writer-export*"))))
   (t (user-error "Export works in Markdown and Org buffers"))))

;;;; Keymaps

(defvar-keymap ia-writer-command-map
  :doc "Writer commands."
  "f" #'ia-writer-focus-cycle
  "F" #'ia-writer-focus-set
  "t" #'ia-writer-typewriter-mode
  "s" #'ia-writer-style-check-mode
  "n" #'ia-writer-style-next
  "N" #'ia-writer-style-previous
  "h" #'ia-writer-pos-mode
  "H" #'ia-writer-pos-toggle-class
  "c" #'ia-writer-stats
  "g" #'ia-writer-set-goal
  "p" #'ia-writer-preview
  "e" #'ia-writer-export
  "m" #'ia-writer-toggle-mode-line
  "<" #'ia-writer-decrease-width
  ">" #'ia-writer-increase-width
  "=" #'ia-writer-adjust-width)
(fset 'ia-writer-command-map ia-writer-command-map)

(defvar ia-writer-mode-map
  (let ((m (make-sparse-keymap)))
    (define-key m (kbd "RET")
                '(menu-item "" ia-writer-return
                            :filter (lambda (cmd) (and ia-writer-smart-return cmd))))
    (define-key m (kbd "S-<return>")
                '(menu-item "" ia-writer-hard-break
                            :filter (lambda (cmd) (and (derived-mode-p 'markdown-mode) cmd))))
    ;; olivetti-style width keys
    (define-key m (kbd "C-c {") #'ia-writer-decrease-width)
    (define-key m (kbd "C-c }") #'ia-writer-increase-width)
    (when ia-writer-keymap-prefix
      (define-key m (kbd ia-writer-keymap-prefix) 'ia-writer-command-map))
    m)
  "Keymap for `ia-writer-mode'.")

;;;; The mode

(defvar ia-writer--timers nil)

(defun ia-writer--ensure-timers ()
  "Start the global idle timers and hooks once."
  (unless ia-writer--timers
    (setq ia-writer--timers
          (list (run-with-idle-timer 0.3 t #'ia-writer--update-stats)
                (run-with-idle-timer ia-writer-fade-delay t #'ia-writer--unfade-all)
                (run-with-idle-timer 0.5 t #'ia-writer--pos-tick)))
    (add-hook 'window-size-change-functions #'ia-writer--update-windows)
    (add-hook 'window-buffer-change-functions #'ia-writer--update-windows)
    (add-hook 'enable-theme-functions #'ia-writer--refresh-all)
    (add-hook 'disable-theme-functions #'ia-writer--refresh-all)))

(defvar-local ia-writer--enabled-visual-line nil)
(defvar-local ia-writer--disabled-modes nil)

(defun ia-writer--post-command ()
  "Per-command updates in writer buffers."
  (when ia-writer-focus (ia-writer--focus-update))
  (when (use-region-p) (force-mode-line-update)))

(defun ia-writer--disable-modes ()
  "Turn off `ia-writer-disable-modes', remembering what was on."
  (dolist (m ia-writer-disable-modes)
    (when (and (boundp m) (symbol-value m) (fboundp m))
      (funcall m -1)
      (cl-pushnew m ia-writer--disabled-modes))))

(defun ia-writer--disable-modes-later (buf)
  "Disable modes in BUF again after globalized modes have run."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (when ia-writer-mode (ia-writer--disable-modes)))))

(defun ia-writer--enable ()
  "Turn on the writer look and behaviour in this buffer."
  (ia-writer--disable-modes)
  (run-at-time 0 nil #'ia-writer--disable-modes-later (current-buffer))
  (run-at-time 0 nil #'ia-writer--refresh-buffer-windows (current-buffer))
  (unless visual-line-mode
    (visual-line-mode 1)
    (setq ia-writer--enabled-visual-line t))
  (when ia-writer-line-spacing
    (setq-local line-spacing ia-writer-line-spacing))
  (setq-local sentence-end-double-space nil)
  (when ia-writer-mode-line
    (setq-local mode-line-format ia-writer--mode-line-format))
  (ia-writer--apply-faces)
  (jit-lock-register #'ia-writer--prefix-region)
  (setq ia-writer--keywords (ia-writer--make-keywords))
  (font-lock-add-keywords nil ia-writer--keywords 'append)
  (font-lock-flush)
  (add-hook 'window-size-change-functions #'ia-writer--set-window nil t)
  (add-hook 'window-configuration-change-hook #'ia-writer--set-buffer-windows nil t)
  (unless (local-variable-p 'split-window-preferred-function)
    (setq ia-writer--split-preferred split-window-preferred-function))
  (setq-local split-window-preferred-function #'ia-writer-split-window-sensibly)
  (add-hook 'post-command-hook #'ia-writer--post-command nil t)
  (add-hook 'post-self-insert-hook #'ia-writer--fade nil t)
  (add-hook 'text-scale-mode-hook #'ia-writer--text-scale-changed nil t)
  (ia-writer--ensure-timers)
  (setq ia-writer--words-tick -1)
  (ia-writer--update-stats)
  (dolist (f ia-writer-local-effects) (funcall f 1))
  (ia-writer--set-buffer-windows)
  (ia-writer--update-windows)
  (run-hooks 'ia-writer-mode-enable-hook))

(defun ia-writer--disable ()
  "Undo `ia-writer--enable'."
  (setq ia-writer-focus nil)
  (mapc #'delete-overlay ia-writer--focus-ovs)
  (dolist (m ia-writer--focus-paused) (funcall m 1))
  (setq ia-writer--focus-paused nil)
  (ia-writer-typewriter-mode -1)
  (ia-writer-style-check-mode -1)
  (ia-writer-pos-mode -1)
  (jit-lock-unregister #'ia-writer--prefix-region)
  ;; remove the line prefixes (also any set by older versions)
  (with-silent-modifications
    (remove-text-properties (point-min) (point-max) '(line-prefix nil wrap-prefix nil)))
  (font-lock-remove-keywords nil ia-writer--keywords)
  (font-lock-flush)
  (mapc #'face-remap-remove-relative ia-writer--remaps)
  (setq ia-writer--remaps nil)
  (when ia-writer-line-spacing (kill-local-variable 'line-spacing))
  (dolist (v '(sentence-end-double-space mode-line-format))
    (kill-local-variable v))
  (when ia-writer--enabled-visual-line
    (visual-line-mode -1)
    (setq ia-writer--enabled-visual-line nil))
  (dolist (m ia-writer--disabled-modes) (funcall m 1))
  (setq ia-writer--disabled-modes nil)
  (remove-hook 'post-command-hook #'ia-writer--post-command t)
  (remove-hook 'post-self-insert-hook #'ia-writer--fade t)
  (remove-hook 'text-scale-mode-hook #'ia-writer--text-scale-changed t)
  (dolist (f ia-writer-local-effects) (funcall f -1))
  (remove-hook 'window-size-change-functions #'ia-writer--set-window t)
  (remove-hook 'window-configuration-change-hook #'ia-writer--set-buffer-windows t)
  (kill-local-variable 'split-window-preferred-function)
  (ia-writer--set-buffer-windows)
  (ia-writer--update-windows)
  (run-hooks 'ia-writer-mode-disable-hook))

;;;###autoload
(define-minor-mode ia-writer-mode
  "Calm, focused writing: one column, dimmed markup, minimal mode line.

\\{ia-writer-mode-map}"
  :lighter nil
  :keymap ia-writer-mode-map
  (if ia-writer-mode (ia-writer--enable) (ia-writer--disable)))

(defun ia-writer--turn-on ()
  "Turn on `ia-writer-mode' in buffers whose major mode is listed."
  (when (and (not (minibufferp))
             (apply #'derived-mode-p ia-writer-major-modes)
             (not (memq major-mode ia-writer-major-modes-exceptions)))
    (ia-writer-mode 1)))

;;;###autoload
(define-globalized-minor-mode global-ia-writer-mode ia-writer-mode ia-writer--turn-on
  :group 'ia-writer)

(provide 'ia-writer)

;;; ia-writer.el ends here

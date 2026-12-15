;;; my-input-tests.el --- Test IME state without touching the desktop -*- lexical-binding: t; -*-

(require 'ert)
(require 'cl-lib)
(require 'my-input)

(defmacro my-input-test--with-ime (&rest body)
  "Model the native backend using a mutable simulated MODE."
  (declare (indent 0))
  `(with-temp-buffer
     (let ((my-input--context nil) (mode 'en) (calls nil))
       (cl-letf (((symbol-function 'my-input--control)
                  (lambda (&optional requested)
                    (push requested calls)
                    (prog1 mode (when requested (setq mode requested))))))
         ,@body))))

(ert-deftest my-input-insert-replace-and-manual-english ()
  (my-input-test--with-ime
    (my-input--transition 'normal)
    (my-input--transition 'insert)
    (setq mode 'zh calls nil)
    (my-input--transition 'replace)
    (should-not calls)
    (my-input--transition 'normal)
    (should (eq mode 'en))
    (my-input--transition 'insert)
    (should (eq mode 'zh))
    (setq mode 'en)
    (my-input--transition 'normal)
    (my-input--transition 'replace)
    (should (eq mode 'en))))

(ert-deftest my-input-other-buffer-does-not-inherit-saved-choice ()
  (my-input-test--with-ime
    (my-input--transition 'insert)
    (setq mode 'zh)
    (with-temp-buffer
      (my-input--transition 'normal)
      (my-input--transition 'insert)
      (should (eq mode 'en))
      (my-input--transition 'normal))
    (my-input--transition 'insert)
    (should (eq mode 'zh))))

(ert-deftest my-input-search-does-not-replace-edit-choice ()
  (my-input-test--with-ime
    (my-input--transition 'insert)
    (my-input--transition 'normal)
    (my-input--prompt-start)
    (setq mode 'zh)
    (my-input--prompt-end)
    (should (eq mode 'en))
    (should (eq my-input--choice 'en))
    (my-input--transition 'insert)
    (setq mode 'zh)
    (my-input--prompt-start)
    (setq mode 'en)
    (my-input--prompt-end)
    (should (eq mode 'zh))))

(ert-deftest my-input-unavailable-layout-preserves-choice ()
  (my-input-test--with-ime
    (setq my-input--choice 'zh)
    (my-input--transition 'insert)
    (setq mode nil)
    (my-input--transition 'normal)
    (should (eq my-input--choice 'zh))))

(ert-deftest my-input-no-fallback-after-rejected-hwnd ()
  (let ((my-input-backend 'native) (window-system 'w32) reached)
    (cl-letf (((symbol-function 'frame-focus-state) (lambda (&optional _) t))
              ((symbol-function 'frame-parameter) (lambda (_frame _name) "42"))
              ((symbol-function 'my-ime-control)
               (lambda (id requested)
                 (setq reached (list id requested)) nil))
              ((symbol-function 'w32-get-ime-open-status) (lambda () (ert-fail "fallback"))))
      (should-not (my-input--control 'zh))
      (should (equal reached '(42 zh))))))

(ert-deftest my-input-builtin-only-for-chinese-layout ()
  (let ((my-input-backend 'builtin) (window-system 'w32) (language #x0409) writes)
    (cl-letf (((symbol-function 'frame-focus-state) (lambda (&optional _) t))
              ((symbol-function 'w32-get-keyboard-layout) (lambda () (cons language 0)))
              ((symbol-function 'w32-get-ime-open-status) (lambda () t))
              ((symbol-function 'w32-set-ime-open-status) (lambda (open) (push open writes))))
      (should-not (my-input--control 'en))
      (should-not writes)
      (setq language #x0804)
      (should (eq (my-input--control 'en) 'zh))
      (should (equal writes '(nil))))))

;;; my-input-tests.el ends here

;;; ws-input-tests.el --- Test IME state without touching the desktop -*- lexical-binding: t; -*-

(require 'ert)
(require 'cl-lib)
(require 'ws-input)

(defmacro ws-input-test--with-ime (&rest body)
  "Model the native backend using a mutable simulated MODE."
  (declare (indent 0))
  `(with-temp-buffer
     (let ((ws-input--context nil) (mode 'en) (calls nil))
       (cl-letf (((symbol-function 'ws-input--control)
                  (lambda (&optional requested)
                    (push requested calls)
                    (prog1 mode (when requested (setq mode requested))))))
         ,@body))))

(ert-deftest ws-input-insert-replace-and-manual-english ()
  (ws-input-test--with-ime
    (ws-input--transition 'normal)
    (ws-input--transition 'insert)
    (setq mode 'zh calls nil)
    (ws-input--transition 'replace)
    (should-not calls)
    (ws-input--transition 'normal)
    (should (eq mode 'en))
    (ws-input--transition 'insert)
    (should (eq mode 'zh))
    (setq mode 'en)
    (ws-input--transition 'normal)
    (ws-input--transition 'replace)
    (should (eq mode 'en))))

(ert-deftest ws-input-other-buffer-does-not-inherit-saved-choice ()
  (ws-input-test--with-ime
    (ws-input--transition 'insert)
    (setq mode 'zh)
    (with-temp-buffer
      (ws-input--transition 'normal)
      (ws-input--transition 'insert)
      (should (eq mode 'en))
      (ws-input--transition 'normal))
    (ws-input--transition 'insert)
    (should (eq mode 'zh))))

(ert-deftest ws-input-search-does-not-replace-edit-choice ()
  (ws-input-test--with-ime
    (ws-input--transition 'insert)
    (ws-input--transition 'normal)
    (ws-input--prompt-start)
    (setq mode 'zh)
    (ws-input--prompt-end)
    (should (eq mode 'en))
    (should (eq ws-input--choice 'en))
    (ws-input--transition 'insert)
    (setq mode 'zh)
    (ws-input--prompt-start)
    (setq mode 'en)
    (ws-input--prompt-end)
    (should (eq mode 'zh))))

(ert-deftest ws-input-unavailable-layout-preserves-choice ()
  (ws-input-test--with-ime
    (setq ws-input--choice 'zh)
    (ws-input--transition 'insert)
    (setq mode nil)
    (ws-input--transition 'normal)
    (should (eq ws-input--choice 'zh))))

(ert-deftest ws-input-no-fallback-after-rejected-hwnd ()
  (let ((ws-input-backend 'native) (window-system 'w32) reached)
    (cl-letf (((symbol-function 'frame-focus-state) (lambda (&optional _) t))
              ((symbol-function 'frame-parameter) (lambda (_frame _name) "42"))
              ((symbol-function 'ws-ime-control)
               (lambda (id requested)
                 (setq reached (list id requested)) nil))
              ((symbol-function 'w32-get-ime-open-status) (lambda () (ert-fail "fallback"))))
      (should-not (ws-input--control 'zh))
      (should (equal reached '(42 zh))))))

(ert-deftest ws-input-builtin-only-for-chinese-layout ()
  (let ((ws-input-backend 'builtin) (window-system 'w32) (language #x0409) writes)
    (cl-letf (((symbol-function 'frame-focus-state) (lambda (&optional _) t))
              ((symbol-function 'w32-get-keyboard-layout) (lambda () (cons language 0)))
              ((symbol-function 'w32-get-ime-open-status) (lambda () t))
              ((symbol-function 'w32-set-ime-open-status) (lambda (open) (push open writes))))
      (should-not (ws-input--control 'en))
      (should-not writes)
      (setq language #x0804)
      (should (eq (ws-input--control 'en) 'zh))
      (should (equal writes '(nil))))))

;;; ws-input-tests.el ends here

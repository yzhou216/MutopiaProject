The Mutopia Project
===================

The Mutopia Project offers sheet music based on editions in the public
domain. All sheet music is written in `LilyPond
<http://lilypond.org>`_ by volunteers and the entire archive is openly
available for download. If you are new to the project please visit
`MutopiaProject.org <http://www.mutopiaproject.org>`_ and browse the
sheet music.

This GITHUB repository is made available to promote this volunteer
effort. There is a
`wiki <https://github.com/MutopiaProject/MutopiaProject/wiki>`_
available if you are interested in contributing using GITHUB.
Please see the main website
`contribution page <http://www.mutopiaproject.org/contribute.html>`_ for
information on how to submit by email if you are not comfortable with GITHUB.

Building the archive and the website
------------------------------------

The ``Makefile`` at the root engraves every piece and builds the website
into ``dist/``, which is deployed as static files.  It needs LilyPond, jq,
taplo, zip, Haunt, and Pagefind on the ``PATH``, which the shell of the
flake provides::

    nix develop --command make --jobs="$(nproc)"

The package of the flake runs the same Makefile in the Nix sandbox and
installs the website into ``result/``, without the reuse of earlier
builds that make gives::

    nix build

``make pieces`` engraves the pieces under ``ftp/`` into ``dist/ftp/``,
with A4 and US letter PDFs, MIDI, the LilyPond source, and a preview of
each.  A piece that declares an older LilyPond version is converted with
``convert-ly`` in a scratch copy, and the files in ``ftp/`` stay as they
are.  ``PIECES_UNDER=ftp/BachJS`` limits a build to the pieces under a
directory.  Each directory directly under ``ftp/`` is the key of a
composer in ``datafiles/composers.toml``, which gives the name and the
dates that the website shows.  ``make check`` lists the pieces that did
not engrave, with their logs in ``build/logs/``, the pieces whose scores
lack characters, and the composers that have no entry in
``datafiles/composers.toml``.

``make site`` builds the website from the metadata of the pieces and the
data files in ``datafiles/`` with
`Haunt <https://dthompson.dev/projects/haunt.html>`_ and indexes it for
search with `Pagefind <https://pagefind.app>`_.  ``make serve`` serves
``dist/`` on ``http://localhost:8000``, and ``make install prefix=DIR``
copies it into ``DIR``.  ``make help`` lists the targets and variables.

make engraves a piece again only when its files, LilyPond, or the
engraving script change, whatever the modification times of the files.
On every push to master, GitHub Actions splits the pieces over 16 jobs
that each run ``make pack`` and cache their output.  One more job runs
``make unpack`` and ``make site`` on the outputs of all of them and
deploys ``dist/`` to GitHub Pages.  ``nix flake check`` builds five
pieces and the website around them.

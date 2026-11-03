@echo off
rem Duplo clique: pede permissao de administrador e roda o instalador do PC de casa.
powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File \"%~dp0instalar-pc-casa.ps1\"'"

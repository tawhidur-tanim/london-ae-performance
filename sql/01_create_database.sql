if db_id('LondonAE') is null create database LondonAE;
go
use LondonAE;
go
if schema_id('staging') is null exec ('create schema staging');
if schema_id('dw')      is null exec ('create schema dw');
if schema_id('report')  is null exec ('create schema report');
go

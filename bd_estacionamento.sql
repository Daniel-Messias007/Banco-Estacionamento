drop database if exists bd_estacionamento;

create database if not exists bd_estacionamento;
use bd_estacionamento;

create table tb_cliente (
cd_cliente int primary key auto_increment,
nr_cpf char(11) unique,
nr_cnpj char(14) unique,
nm_cliente varchar(50) not null,
tp_cliente varchar(10) not null,
nr_telefone varchar(13) not null,
ds_logradouro varchar(100),
nr_endereco int,
ds_complemento varchar(50),
nm_bairro varchar(50),
nm_cidade varchar(50),
sg_estado char(2),nr_cep char(8),
check(tp_cliente in ('REGULAR', 'JURIDICO', 'AVULSO')),
check((tp_cliente = 'JURIDICO' and nr_cnpj is not null and nr_cpf is null)
or (tp_cliente in ('REGULAR', 'AVULSO') and nr_cpf is not null and nr_cnpj is null))
);

create table tb_veiculo (
cd_veiculo int primary key auto_increment,
nr_placa char(7) not null unique,
nm_marca varchar(15) not null,
nm_modelo varchar(50) not null,
nr_ano char(4) not null,
nm_cor varchar(15) not null,
fk_cd_cliente int not null,
foreign key (fk_cd_cliente) references tb_cliente(cd_cliente)
);

create table tb_vagas (
cd_vagas int primary key auto_increment,
nr_vaga int not null unique,
qt_vagas int not null,
qt_vagas_ocupadas int not null,
qt_disponibilidade int not null,
vl_vagas decimal(8,2) not null,
id_status varchar(10) not null,
hr_vaga varchar(8) not null,
fk_cd_veiculo int,
foreign key (fk_cd_veiculo) references tb_veiculo(cd_veiculo)
);

create table tb_reserva_vaga (
cd_reserva int primary key auto_increment,
dt_reserva date not null,
hr_reserva varchar(8) not null,
vl_reserva decimal(8,2) not null,
fk_cd_cliente int not null,
fk_cd_veiculo int not null,
fk_cd_vaga int not null,
foreign key (fk_cd_cliente) references tb_cliente(cd_cliente),
foreign key (fk_cd_veiculo) references tb_veiculo(cd_veiculo),
foreign key (fk_cd_vaga) references tb_vagas(cd_vagas)
);

create table tb_contrato (
cd_contrato int primary key auto_increment,
qt_vagas int not null,
dt_inicio datetime not null,
dt_fim datetime not null,
forma_pagamento varchar(20) not null,
qt_parcelas int,
vl_total_pagamento decimal(10,2) not null,
vl_mensalidade decimal(10,2) not null,
tp_contrato varchar(20) not null,
st_contrato varchar(25) not null,
fk_cd_cliente int not null,
foreign key (fk_cd_cliente) references tb_cliente(cd_cliente)
);

create table tb_locacao (
cd_locacao int primary key auto_increment,
hr_locacao varchar(10),
fk_cd_vaga int not null,
fk_cd_contrato int,
foreign key (fk_cd_vaga) references tb_vagas(cd_vagas),
foreign key (fk_cd_contrato) references tb_contrato(cd_contrato)
);

create table tb_pagamento (
cd_pagamento int primary key auto_increment,
vl_pagamento decimal(10,2) not null,
dt_pagamento date null,
id_status_pagamento varchar(10) not null,
nr_parcela int,
dt_vencimento date,
fk_cd_contrato int,
fk_cd_cliente int not null,
fk_cd_reserva int,
foreign key (fk_cd_cliente) references tb_cliente(cd_cliente),
foreign key (fk_cd_contrato) references tb_contrato(cd_contrato),
foreign key (fk_cd_reserva) references tb_reserva_vaga(cd_reserva)
);

create table tb_convenio (
cd_comprovante int primary key auto_increment,
nm_empresa varchar(50),
vl_desconto decimal(8,2),
fk_cd_cliente int,
fk_cd_reserva int,
foreign key (fk_cd_cliente) references tb_cliente(cd_cliente),
foreign key (fk_cd_reserva) references tb_reserva_vaga(cd_reserva)
);

create table tb_contratos_finalizados (
cd_contrato_original int primary key,
qt_vagas int not null,
dt_inicio datetime not null,
dt_fim datetime not null,
forma_pagamento varchar(20) not null,
qt_parcelas int,
vl_total_pagamento decimal(10,2) not null,
vl_mensalidade decimal(10,2) not null,
tp_contrato varchar(20) not null,
st_contrato varchar(25) not null,
dt_arquivamento datetime not null,
fk_cd_cliente int not null,
foreign key (fk_cd_cliente) references tb_cliente(cd_cliente)
);

create table tb_historico_precos (
cd_historico int primary key auto_increment,
dt_alteracao datetime not null,
vl_preco_antigo decimal(8,2) not null,
vl_preco_novo decimal(8,2) not null,
nm_usuario varchar(100) not null,
fk_cd_vagas int not null,
foreign key (fk_cd_vagas) references tb_vagas(cd_vagas)
);

create table tb_locacao_finalizados (
cd_locacao_original int primary key,
hr_locacao varchar(10),
fk_cd_vaga int not null,
cd_contrato_original int not null,
foreign key (fk_cd_vaga) references tb_vagas(cd_vagas)
);

create table tb_pagamentos_finalizados (
cd_pagamento_original int primary key,
vl_pagamento decimal(10,2) not null,
dt_pagamento date,
id_status_pagamento varchar(10) not null,
fk_cd_cliente int not null,
fk_cd_reserva int,
cd_contrato_original int not null,
nr_parcela int,
dt_vencimento date
);

delimiter $$

drop procedure if exists sp_arquivar_contratos $$

create procedure sp_arquivar_contratos()
begin

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        DROP TEMPORARY TABLE IF EXISTS tmp_contratos_arquivar;
        RESIGNAL;
    END;

	drop temporary table if exists tmp_contratos_arquivar;

    start transaction;

    create temporary table tmp_contratos_arquivar (
        cd_contrato INT PRIMARY KEY
    );
    
    insert into tmp_contratos_arquivar (cd_contrato)
    select c.cd_contrato from tb_contrato c
    where c.st_contrato = 'ENCERRADO'
    
    and exists (select 1 from tb_pagamento p where p.fk_cd_contrato = c.cd_contrato)
    
    and not exists (select 1 from tb_pagamento p where p.fk_cd_contrato = c.cd_contrato and p.id_status_pagamento <> 'PAGO')
    
    and not exists (select 1 from tb_contratos_finalizados f where f.cd_contrato_original = c.cd_contrato);
    
    insert into tb_contratos_finalizados(
        cd_contrato_original,
        fk_cd_cliente,
        qt_vagas,
        dt_inicio,
        dt_fim,
        forma_pagamento,
        qt_parcelas,
        vl_total_pagamento,
        vl_mensalidade,
        tp_contrato,
        st_contrato,
        dt_arquivamento
    )
    select
        c.cd_contrato,
        c.fk_cd_cliente,
        c.qt_vagas,
        c.dt_inicio,
        c.dt_fim,
        c.forma_pagamento,
        c.qt_parcelas,
        c.vl_total_pagamento,
        c.vl_mensalidade,
        c.tp_contrato,
        c.st_contrato,
        NOW()
	from tb_contrato as c
    inner join tmp_contratos_arquivar as t
    on t.cd_contrato = c.cd_contrato;
    
    insert into tb_pagamentos_finalizados(
		cd_pagamento_original,
        vl_pagamento,
        dt_pagamento,
        id_status_pagamento,
        fk_cd_cliente,
        fk_cd_reserva,
        cd_contrato_original,
        nr_parcela,
        dt_vencimento
    )
    select
		p.cd_pagamento,
        p.vl_pagamento,
        p.dt_pagamento,
        p.id_status_pagamento,
        p.fk_cd_cliente,
        p.fk_cd_reserva,
        p.fk_cd_contrato,
        p.nr_parcela,
        p.dt_vencimento
	from tb_pagamento as p
    inner join tmp_contratos_arquivar as t
	on t.cd_contrato = p.fk_cd_contrato;
    
    insert into tb_locacao_finalizados(
		cd_locacao_original,
        hr_locacao,
        fk_cd_vaga,
        cd_contrato_original
    )
    select
		l.cd_locacao,
        l.hr_locacao,
        l.fk_cd_vaga,
        l.fk_cd_contrato
	from tb_locacao as l
    inner join tmp_contratos_arquivar as t
	on t.cd_contrato = l.fk_cd_contrato;
    
    delete l 
	from tb_locacao as l
    inner join tmp_contratos_arquivar as t
    on t.cd_contrato = l.fk_cd_contrato;
    
    delete p 
	from tb_pagamento p
    inner join tmp_contratos_arquivar t
    on t.cd_contrato = p.fk_cd_contrato;
    
    delete c from tb_contrato c
    inner join tmp_contratos_arquivar t
    on t.cd_contrato = c.cd_contrato;
    
    commit;
    
    drop temporary table if exists tmp_contratos_arquivar;

end $$

delimiter ;

SET SQL_SAFE_UPDATES = 0;
call sp_arquivar_contratos();
SET SQL_SAFE_UPDATES = 1;


INSERT INTO tb_cliente
(cd_cliente, nr_cpf, nr_cnpj, nm_cliente, tp_cliente, nr_telefone)
VALUES
(1, '11111111111', NULL, 'Joao Silva', 'REGULAR', '13999990001'),
(2, '22222222222', NULL, 'Maria Souza', 'REGULAR', '13999990002'),
(3, '33333333333', NULL, 'Pedro Santos', 'REGULAR', '13999990003'),
(4, '44444444444', NULL, 'Ana Oliveira', 'REGULAR', '13999990004');

INSERT INTO tb_veiculo
(cd_veiculo, nr_placa, nm_marca, nm_modelo, nr_ano, nm_cor, fk_cd_cliente)
VALUES
(1, 'ABC1D23', 'Fiat', 'Uno', '2010', 'Branco', 1),
(2, 'DEF4G56', 'Toyota', 'Corolla', '2022', 'Preto', 2),
(3, 'GHI7J89', 'Honda', 'Civic', '2020', 'Prata', 3),
(4, 'JKL1M23', 'Volkswagen', 'Gol', '2015', 'Vermelho', 4);

INSERT INTO tb_vagas
(cd_vagas, nr_vaga, qt_vagas, qt_vagas_ocupadas,
 qt_disponibilidade, vl_vagas, id_status, hr_vaga, fk_cd_veiculo)
VALUES
(1, 101, 1, 1, 0, 150.00, 'OCUPADA', '24 HORAS', 1),
(2, 102, 1, 1, 0, 200.00, 'OCUPADA', '24 HORAS', 2),
(3, 103, 1, 1, 0, 180.00, 'OCUPADA', '24 HORAS', 3),
(4, 104, 1, 1, 0, 120.00, 'OCUPADA', '24 HORAS', 4);

INSERT INTO tb_contrato
(cd_contrato, qt_vagas, dt_inicio, dt_fim, forma_pagamento,
 qt_parcelas, vl_total_pagamento, vl_mensalidade,
 tp_contrato, st_contrato, fk_cd_cliente)
VALUES

(1, 1, '2025-01-01 08:00:00', '2025-06-30 18:00:00',
 'PIX', 2, 300.00, 150.00, 'MENSAL', 'ENCERRADO', 1),
	
(2, 1, '2025-02-01 08:00:00', '2025-07-31 18:00:00',
 'CARTAO', 2, 400.00, 200.00, 'MENSAL', 'ENCERRADO', 2),
	
(3, 1, '2025-01-01 08:00:00', '2027-12-31 18:00:00',
 'PIX', 12, 2160.00, 180.00, 'MENSAL', 'ATIVO', 3),
	
(4, 1, '2025-03-01 08:00:00', '2025-08-31 18:00:00',
 'DINHEIRO', 2, 240.00, 120.00, 'MENSAL', 'ENCERRADO', 4);

INSERT INTO tb_locacao
(cd_locacao, hr_locacao, fk_cd_vaga, fk_cd_contrato)
VALUES (1, '08:00', 1, 1),
(2, '09:00', 2, 2),
(3, '10:00', 3, 3),
(4, '11:00', 4, 4);

INSERT INTO tb_pagamento
(cd_pagamento, vl_pagamento, dt_pagamento, id_status_pagamento,
 fk_cd_cliente, fk_cd_reserva, fk_cd_contrato, nr_parcela, dt_vencimento)
VALUES
(1, 150.00, '2025-02-01', 'PAGO', 1, NULL, 1, 1, '2025-02-01'),
(2, 150.00, '2025-03-01', 'PAGO', 1, NULL, 1, 2, '2025-03-01'),

(3, 200.00, '2025-03-01', 'PAGO', 2, NULL, 2, 1, '2025-03-01'),
(4, 200.00, NULL, 'PENDENTE', 2, NULL, 2, 2, '2025-04-01'),

(5, 180.00, '2025-04-01', 'PAGO', 3, NULL, 3, 1, '2025-04-01');


SELECT * FROM tb_contrato;
SELECT * FROM tb_pagamento;
SELECT * FROM tb_locacao;

SELECT * FROM tb_contratos_finalizados;
SELECT * FROM tb_pagamentos_finalizados;
SELECT * FROM tb_locacao_finalizados;


DELIMITER //

CREATE PROCEDURE vagas_livres()
BEGIN
    SELECT nr_vaga AS Vaga, hr_vaga AS Periodo, qt_disponibilidade AS Disponiveis
    FROM tb_vagas
    WHERE id_status = 'LIVRE'
    AND qt_disponibilidade > 0;
END//

DELIMITER ;

CALL vagas_livres();


DELIMITER //

CREATE PROCEDURE proxima_vaga()
BEGIN
    SELECT
        nr_vaga AS 'Proxima vaga'
    FROM tb_vagas
    WHERE id_status = 'LIVRE'
    AND qt_disponibilidade > 0
    ORDER BY nr_vaga
    LIMIT 1;
END//

DELIMITER ;

CALL proxima_vaga();

alter table tb_pagamento
    add constraint chk_status_pagamento
        check (id_status_pagamento in ('PAGO', 'PENDENTE'));


delimiter $$

drop procedure if exists sp_gerar_mensalidades $$

create procedure sp_gerar_mensalidades(in p_cd_contrato int)
begin
    declare v_cliente int;
    declare v_forma varchar(20);
    declare v_parcelas int;
    declare v_total decimal(10,2);
    declare v_inicio date;
    declare v_valor_parcela decimal(10,2);
    declare v_valor_atual decimal(10,2);
    declare i int default 1;

    select fk_cd_cliente, forma_pagamento, ifnull(qt_parcelas, 1),
           vl_total_pagamento, date(dt_inicio)
      into v_cliente, v_forma, v_parcelas, v_total, v_inicio
      from tb_contrato
     where cd_contrato = p_cd_contrato;

    if v_cliente is null then
        signal sqlstate '45000'
            set message_text = 'contrato nao encontrado.';
    end if;

    if exists (select 1 from tb_pagamento where fk_cd_contrato = p_cd_contrato) then
        signal sqlstate '45000'
            set message_text = 'ja existem pagamentos gerados para este contrato.';
    end if;

    if v_forma = 'A VISTA' then
        insert into tb_pagamento
            (vl_pagamento, dt_pagamento, id_status_pagamento,
             fk_cd_cliente, fk_cd_contrato, nr_parcela, dt_vencimento)
        values
            (v_total, v_inicio, 'PAGO',
             v_cliente, p_cd_contrato, 1, v_inicio);
    else
        set v_valor_parcela = round(v_total / v_parcelas, 2);

        while i <= v_parcelas do
            if i = v_parcelas then
                set v_valor_atual = v_total - (v_valor_parcela * (v_parcelas - 1));
            else
                set v_valor_atual = v_valor_parcela;
            end if;

            insert into tb_pagamento
                (vl_pagamento, dt_pagamento, id_status_pagamento,
                 fk_cd_cliente, fk_cd_contrato, nr_parcela, dt_vencimento)
            values
                (v_valor_atual, null, 'PENDENTE',
                 v_cliente, p_cd_contrato, i,
                 date_add(v_inicio, interval (i - 1) month));

            set i = i + 1;
        end while;
    end if;
end $$


drop trigger if exists trg_contrato_gera_mensalidades $$

create trigger trg_contrato_gera_mensalidades
after insert on tb_contrato
for each row
begin
    call sp_gerar_mensalidades(new.cd_contrato);
end $$


drop procedure if exists sp_total_mensal $$

create procedure sp_total_mensal(in p_mes int, in p_ano int)
begin
    select
        p_mes as mes,
        p_ano as ano,
        ifnull(sum(case
            when id_status_pagamento = 'PAGO'
             and month(dt_pagamento) = p_mes
             and year(dt_pagamento)  = p_ano
            then vl_pagamento end), 0) as total_recebido,
        ifnull(sum(case
            when id_status_pagamento = 'PENDENTE'
             and month(dt_vencimento) = p_mes
             and year(dt_vencimento)  = p_ano
            then vl_pagamento end), 0) as total_a_receber
    from tb_pagamento;
end $$

delimiter ;1

USE bd_estacionamento;

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_tabela_inadimplentes $$

CREATE PROCEDURE sp_tabela_inadimplentes()
BEGIN
    DROP TEMPORARY TABLE IF EXISTS Inadimplentes;

    CREATE TEMPORARY TABLE Inadimplentes AS
    SELECT
        c.cd_cliente,
        c.nm_cliente,
        c.nr_cpf,
        c.nr_cnpj,
        c.nr_telefone,
        c.ds_logradouro,
        c.nr_endereco,
        c.ds_complemento,
        c.nm_bairro,
        c.nm_cidade,
        c.sg_estado,
        c.nr_cep,
        p.cd_pagamento,
        p.nr_parcela,
        p.vl_pagamento,
        p.dt_vencimento,
        p.id_status_pagamento,
        DATEDIFF(CURDATE(), p.dt_vencimento) AS dias_atraso
    FROM tb_cliente c
    INNER JOIN tb_pagamento p
        ON c.cd_cliente = p.fk_cd_cliente
    WHERE p.id_status_pagamento <> 'PAGO'
      AND p.dt_vencimento >= DATE_FORMAT(
          CURDATE() - INTERVAL 1 MONTH, '%Y-%m-01'
      )
      AND p.dt_vencimento < DATE_FORMAT(
          CURDATE(), '%Y-%m-01'
      );
END $$

DROP TRIGGER IF EXISTS trg_historico_precos $$

CREATE TRIGGER trg_historico_precos
AFTER UPDATE ON tb_vagas
FOR EACH ROW
BEGIN
    IF NOT (OLD.vl_vagas <=> NEW.vl_vagas) THEN
        INSERT INTO tb_historico_precos (
            dt_alteracao,
            vl_preco_antigo,
            vl_preco_novo,
            nm_usuario,
            fk_cd_vagas
        )
        VALUES (
            NOW(),
            OLD.vl_vagas,
            NEW.vl_vagas,
            CURRENT_USER(),
            OLD.cd_vagas
        );
    END IF;
END $$

DELIMITER ;

CALL sp_tabela_inadimplentes();

SELECT * FROM Inadimplentes;

UPDATE tb_vagas
SET vl_vagas = 175.00
WHERE cd_vagas = 1;

SELECT * FROM tb_historico_precos;

UPDATE tb_vagas
SET vl_vagas = 150.00
WHERE cd_vagas = 1;

SELECT
    h.cd_historico,
    h.dt_alteracao,
    h.vl_preco_antigo,
    h.vl_preco_novo,
    h.nm_usuario,
    h.fk_cd_vagas,
    v.nr_vaga
FROM tb_historico_precos h
INNER JOIN tb_vagas v
    ON h.fk_cd_vagas = v.cd_vagas
ORDER BY h.cd_historico;

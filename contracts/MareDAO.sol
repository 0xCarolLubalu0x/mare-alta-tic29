// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title Mare DAO — Governança Comunitária
 * @notice Propostas e votações ponderadas pelo engajamento comprovado.
 * @dev Peso de voto = tokens em staking + (selos × 10 MARE).
 * Proteção contra double voting via mapping aninhado.
 * Autora: Caroline Lopes
 */
interface IMareToken {
    function balanceOf(address account) external view returns (uint256);
}

interface ISeloComunidade {
    function selosDeParticipante(address participante) external view returns (uint256);
}

interface IMareStaking {
    function stakes(address participante) external view returns (uint256 quantidade, uint256 timestampInicio, uint256 recompensasAcumuladas);
}

contract MareDAO is Ownable, ReentrancyGuard {

    error PropostaInexistente();
    error PropostaEncerrada();
    error PropostaAberta();
    error JaVotou();
    error PesoInsuficiente();
    error DescricaoInvalida();
    error PeriodoInsuficiente();

    enum StatusProposta { Ativa, Aprovada, Rejeitada }

    struct Proposta {
        uint256 id;
        string descricao;
        address proponente;
        uint256 votosFavor;
        uint256 votosContra;
        uint256 encerramento;
        StatusProposta status;
    }

    IMareToken public immutable mareToken;
    ISeloComunidade public immutable seloComunidade;
    IMareStaking public immutable mareStaking;

    uint256 public duracao = 7 days;
    uint256 public pesoMinimoParaVotar = 1e18;

    uint256 private _proximoId;
    mapping(uint256 => Proposta) public propostas;
    mapping(uint256 => mapping(address => bool)) public votou;

    event PropostaCriada(uint256 indexed id, address indexed proponente, string descricao, uint256 encerramento);
    event VotoRegistrado(uint256 indexed id, address indexed votante, bool favor, uint256 peso);
    event PropostaEncerradaEvt(uint256 indexed id, StatusProposta resultado);

    constructor(
        address _mareToken,
        address _seloComunidade,
        address _mareStaking
    ) Ownable(msg.sender) {
        mareToken = IMareToken(_mareToken);
        seloComunidade = ISeloComunidade(_seloComunidade);
        mareStaking = IMareStaking(_mareStaking);
    }

    /**
     * @notice Cria uma nova proposta. Requer peso mínimo de 1 MARE em staking.
     */
    function criarProposta(string calldata descricao) external returns (uint256) {
        if (bytes(descricao).length == 0) revert DescricaoInvalida();
        if (_calcularPeso(msg.sender) < pesoMinimoParaVotar) revert PesoInsuficiente();

        uint256 id = _proximoId++;
        uint256 encerramento = block.timestamp + duracao;

        propostas[id] = Proposta({
            id: id,
            descricao: descricao,
            proponente: msg.sender,
            votosFavor: 0,
            votosContra: 0,
            encerramento: encerramento,
            status: StatusProposta.Ativa
        });

        emit PropostaCriada(id, msg.sender, descricao, encerramento);
        return id;
    }

    /**
     * @notice Vota em uma proposta ativa. Peso calculado no momento do voto.
     */
    function votar(uint256 idProposta, bool favor) external nonReentrant {
        if (idProposta >= _proximoId) revert PropostaInexistente();

        Proposta storage proposta = propostas[idProposta];

        if (block.timestamp > proposta.encerramento) revert PropostaEncerrada();
        if (proposta.status != StatusProposta.Ativa) revert PropostaEncerrada();
        if (votou[idProposta][msg.sender]) revert JaVotou();

        uint256 peso = _calcularPeso(msg.sender);
        if (peso == 0) revert PesoInsuficiente();

        votou[idProposta][msg.sender] = true;

        if (favor) {
            proposta.votosFavor += peso;
        } else {
            proposta.votosContra += peso;
        }

        emit VotoRegistrado(idProposta, msg.sender, favor, peso);
    }

    /**
     * @notice Encerra uma proposta após o período. Qualquer endereço pode chamar.
     */
    function encerrarProposta(uint256 idProposta) external {
        if (idProposta >= _proximoId) revert PropostaInexistente();

        Proposta storage proposta = propostas[idProposta];

        if (block.timestamp <= proposta.encerramento) revert PropostaAberta();
        if (proposta.status != StatusProposta.Ativa) revert PropostaEncerrada();

        proposta.status = proposta.votosFavor > proposta.votosContra
            ? StatusProposta.Aprovada
            : StatusProposta.Rejeitada;

        emit PropostaEncerradaEvt(idProposta, proposta.status);
    }

    function consultarPeso(address participante) external view returns (uint256) {
        return _calcularPeso(participante);
    }

    function consultarProposta(uint256 idProposta) external view returns (Proposta memory) {
        if (idProposta >= _proximoId) revert PropostaInexistente();
        return propostas[idProposta];
    }

    function totalPropostas() external view returns (uint256) {
        return _proximoId;
    }

    function setDuracao(uint256 novaDuracao) external onlyOwner {
        if (novaDuracao < 1 days) revert PeriodoInsuficiente();
        duracao = novaDuracao;
    }

    function setPesoMinimo(uint256 novoMinimo) external onlyOwner {
        pesoMinimoParaVotar = novoMinimo;
    }

    function _calcularPeso(address participante) internal view returns (uint256) {
        (uint256 quantidadeStaked,,) = mareStaking.stakes(participante);
        uint256 quantidadeSelos = seloComunidade.selosDeParticipante(participante);
        return quantidadeStaked + (quantidadeSelos * 10 * 1e18);
    }
}
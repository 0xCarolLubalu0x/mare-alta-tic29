// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

/**
 * @title Mare Staking
 * @notice Trava tokens MARE em troca de recompensas e peso de voto na DAO.
 * @dev Taxa anual ajustada dinamicamente via feed Chainlink ETH/USD (Sepolia).
 * Protegido contra reentrancy. Segue padrão Checks-Effects-Interactions.
 * Autora: Caroline Lopes
 */
interface IMareToken {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
    function mintRecompensa(address participante, uint256 quantidade) external;
    function balanceOf(address account) external view returns (uint256);
}

contract MareStaking is ReentrancyGuard, Ownable {

    error NadaParaSacar();
    error QuantidadeInvalida();
    error EnderecoInvalido();

    IMareToken public immutable mareToken;
    AggregatorV3Interface public immutable priceFeedEthUsd;

    uint256 public taxaBaseAnual = 10;
    uint256 public constant SEGUNDOS_POR_ANO = 365 days;

    struct InfoStake {
        uint256 quantidade;
        uint256 timestampInicio;
        uint256 recompensasAcumuladas;
    }

    mapping(address => InfoStake) public stakes;
    uint256 public totalStaked;

    event TokensTravados(address indexed participante, uint256 quantidade);
    event TokensSacados(address indexed participante, uint256 quantidade, uint256 recompensa);
    event RecompensaColetada(address indexed participante, uint256 recompensa);
    event TaxaAtualizada(uint256 novaTaxa, int256 precoEthUsd);

    /**
     * @param _mareToken Endereço do MareToken deployado.
     * @param _priceFeed Chainlink ETH/USD Sepolia: 0x694AA1769357215DE4FAC081bf1f309aDC325306
     */
    constructor(address _mareToken, address _priceFeed) Ownable(msg.sender) {
        if (_mareToken == address(0) || _priceFeed == address(0)) revert EnderecoInvalido();
        mareToken = IMareToken(_mareToken);
        priceFeedEthUsd = AggregatorV3Interface(_priceFeed);
    }

    /**
     * @notice Trava tokens MARE no contrato.
     * @dev Requer approve prévio do participante para este contrato.
     */
    function travar(uint256 quantidade) external nonReentrant {
        if (quantidade == 0) revert QuantidadeInvalida();

        InfoStake storage stake = stakes[msg.sender];

        if (stake.quantidade > 0) {
            stake.recompensasAcumuladas += _calcularRecompensa(msg.sender);
        }

        bool sucesso = mareToken.transferFrom(msg.sender, address(this), quantidade);
        require(sucesso, "Transferencia falhou");

        stake.quantidade += quantidade;
        stake.timestampInicio = block.timestamp;
        totalStaked += quantidade;

        emit TokensTravados(msg.sender, quantidade);
    }

    /**
     * @notice Retira tokens travados e coleta recompensas acumuladas.
     */
    function sacar() external nonReentrant {
        InfoStake storage stake = stakes[msg.sender];
        if (stake.quantidade == 0) revert NadaParaSacar();

        uint256 recompensaTotal = _calcularRecompensa(msg.sender) + stake.recompensasAcumuladas;
        uint256 quantidadeStaked = stake.quantidade;

        delete stakes[msg.sender];
        totalStaked -= quantidadeStaked;

        bool sucesso = mareToken.transfer(msg.sender, quantidadeStaked);
        require(sucesso, "Transferencia falhou");

        if (recompensaTotal > 0) {
            mareToken.mintRecompensa(msg.sender, recompensaTotal);
        }

        emit TokensSacados(msg.sender, quantidadeStaked, recompensaTotal);
    }

    /**
     * @notice Coleta recompensas sem retirar os tokens travados.
     */
    function coletarRecompensas() external nonReentrant {
        InfoStake storage stake = stakes[msg.sender];
        if (stake.quantidade == 0) revert NadaParaSacar();

        uint256 recompensa = _calcularRecompensa(msg.sender) + stake.recompensasAcumuladas;
        if (recompensa == 0) revert NadaParaSacar();

        stake.recompensasAcumuladas = 0;
        stake.timestampInicio = block.timestamp;

        mareToken.mintRecompensa(msg.sender, recompensa);
        emit RecompensaColetada(msg.sender, recompensa);
    }

    /**
     * @notice Consulta o Chainlink e ajusta a taxa anual conforme preço do ETH.
     * ETH > $3000 → 7% | $1500–$3000 → 10% | < $1500 → 15%
     */
    function atualizarTaxaViaOraculo() external {
        (, int256 preco,,,) = priceFeedEthUsd.latestRoundData();

        uint256 novaTaxa;
        if (preco > 3000e8) {
            novaTaxa = 7;
        } else if (preco > 1500e8) {
            novaTaxa = 10;
        } else {
            novaTaxa = 15;
        }

        taxaBaseAnual = novaTaxa;
        emit TaxaAtualizada(novaTaxa, preco);
    }

    /**
     * @notice Retorna preço atual ETH/USD e timestamp da última atualização.
     */
    function consultarPrecoEth() external view returns (int256, uint256) {
        (, int256 answer,, uint256 updatedAt,) = priceFeedEthUsd.latestRoundData();
        return (answer, updatedAt);
    }

    /**
     * @notice Consulta recompensa pendente de um participante sem sacar.
     */
    function recompensaPendente(address participante) external view returns (uint256) {
        return _calcularRecompensa(participante) + stakes[participante].recompensasAcumuladas;
    }

    function _calcularRecompensa(address participante) internal view returns (uint256) {
        InfoStake storage stake = stakes[participante];
        if (stake.quantidade == 0) return 0;
        uint256 tempoDecorrido = block.timestamp - stake.timestampInicio;
        return (stake.quantidade * taxaBaseAnual * tempoDecorrido) / (100 * SEGUNDOS_POR_ANO);
    }
}
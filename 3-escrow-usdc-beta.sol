// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

// Importar desde OpenZeppelin (librería estándar y auditada)
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

/**
 * CONTRATO ESCROW SIMPLE - SOLO USDC
 * Usa OpenZeppelin para mayor seguridad y simplicidad
 * 
 * ¿Qué hace?
 * 1. Alice deposita USDC para Bob
 * 2. El USDC queda guardado en este contrato
 * 3. Alice puede liberar el USDC para Bob
 * 4. O Alice puede cancelar y recuperar su USDC
 * 
 * Mejoras con OpenZeppelin:
 * - SafeERC20: Maneja tokens de forma más segura
 * - ReentrancyGuard: Protege contra ataques de reentrada
 * - IERC20: Interfaz estándar ya incluida
 */
contract SimpleUSDCEscrow is ReentrancyGuard {
    using SafeERC20 for IERC20;
    
    // Dirección del token USDC en Base Sepolia
    IERC20 public constant USDC = IERC20(0x036CbD53842c5426634e7929541eC2318f3dCF7e);
    
    // Estructura de cada depósito
    struct Deposit {
        address sender;      // Quien depositó (Alice)
        address receiver;    // Quien recibirá (Bob)
        uint256 amount;      // Cantidad de USDC (con 6 decimales)
        bool released;       // ¿Ya se liberó?
        bool refunded;       // ¿Ya se reembolsó?
    }
    
    // Contador de depósitos
    uint256 public depositCount;
    
    // Mapa de todos los depósitos (ID => Deposit)
    mapping(uint256 => Deposit) public deposits;
    
    // Eventos para registrar lo que pasa
    event DepositCreated(uint256 indexed id, address indexed sender, address indexed receiver, uint256 amount);
    event DepositReleased(uint256 indexed id, address receiver, uint256 amount);
    event DepositRefunded(uint256 indexed id, address sender, uint256 amount);
    
    /**
     * PASO 1: CREAR DEPÓSITO
     * 
     * Antes de llamar esta función debes:
     * 1. Ir al contrato USDC (0x036CbD53842c5426634e7929541eC2318f3dCF7e)
     * 2. Llamar approve(direccionDeEsteContrato, _amount)
     * 
     * Parámetros:
     * - _receiver: Dirección de quien recibirá el USDC
     * - _amount: Cantidad de USDC en formato de 6 decimales
     *            Ejemplo: 1 USDC = 1000000
     *                    10 USDC = 10000000
     */
    function createDeposit(address _receiver, uint256 _amount) 
        external 
        nonReentrant 
        returns (uint256) 
    {
        // Validaciones
        require(_receiver != address(0), "Direccion de receptor invalida");
        require(_amount > 0, "Monto debe ser mayor a 0");
        
        // Transferir USDC desde el usuario a este contrato
        // SafeERC20 maneja automáticamente errores y revierte si falla
        USDC.safeTransferFrom(msg.sender, address(this), _amount);
        
        // Crear el depósito
        uint256 depositId = depositCount;
        deposits[depositId] = Deposit({
            sender: msg.sender,
            receiver: _receiver,
            amount: _amount,
            released: false,
            refunded: false
        });
        
        depositCount++;
        
        emit DepositCreated(depositId, msg.sender, _receiver, _amount);
        return depositId;
    }
    
    /**
     * PASO 2A: LIBERAR DINERO A RECEPTOR
     * 
     * Solo el depositante (sender) puede liberar
     * El USDC se envía al receptor (receiver)
     * 
     * Parámetros:
     * - _depositId: El ID del depósito que quieres liberar
     */
    function release(uint256 _depositId) external nonReentrant {
        Deposit storage dep = deposits[_depositId];
        
        // Validaciones
        require(msg.sender == dep.sender, "Solo el depositante puede liberar");
        require(!dep.released, "Este deposito ya fue liberado");
        require(!dep.refunded, "Este deposito ya fue reembolsado");
        require(dep.amount > 0, "Deposito no existe");
        
        // Marcar como liberado ANTES de transferir (patrón checks-effects-interactions)
        dep.released = true;
        
        // Transferir USDC al receptor usando SafeERC20
        USDC.safeTransfer(dep.receiver, dep.amount);
        
        emit DepositReleased(_depositId, dep.receiver, dep.amount);
    }
    
    /**
     * PASO 2B: REEMBOLSAR (CANCELAR)
     * 
     * Solo el depositante (sender) puede cancelar
     * El USDC se devuelve al depositante
     * 
     * Parámetros:
     * - _depositId: El ID del depósito que quieres cancelar
     */
    function refund(uint256 _depositId) external nonReentrant {
        Deposit storage dep = deposits[_depositId];
        
        // Validaciones
        require(msg.sender == dep.sender, "Solo el depositante puede reembolsar");
        require(!dep.released, "No se puede reembolsar, ya fue liberado");
        require(!dep.refunded, "Este deposito ya fue reembolsado");
        require(dep.amount > 0, "Deposito no existe");
        
        // Marcar como reembolsado ANTES de transferir (patrón checks-effects-interactions)
        dep.refunded = true;
        
        // Devolver USDC al depositante usando SafeERC20
        USDC.safeTransfer(dep.sender, dep.amount);
        
        emit DepositRefunded(_depositId, dep.sender, dep.amount);
    }
    
    /**
     * VER INFORMACIÓN DE UN DEPÓSITO
     * 
     * Parámetros:
     * - _depositId: El ID del depósito que quieres consultar
     * 
     * Retorna:
     * - sender: Quien depositó
     * - receiver: Quien recibirá
     * - amount: Cuánto USDC (recuerda 6 decimales)
     * - released: Si ya se liberó
     * - refunded: Si ya se reembolsó
     */
    function getDeposit(uint256 _depositId) external view returns (
        address sender,
        address receiver,
        uint256 amount,
        bool released,
        bool refunded
    ) {
        Deposit memory dep = deposits[_depositId];
        return (dep.sender, dep.receiver, dep.amount, dep.released, dep.refunded);
    }
    
    /**
     * VER CUÁNTOS DEPÓSITOS TOTALES HAY
     */
    function getTotalDeposits() external view returns (uint256) {
        return depositCount;
    }
    
    /**
     * VER LA DIRECCIÓN DEL USDC QUE USA ESTE CONTRATO
     */
    function getUSDCAddress() external pure returns (address) {
        return 0x036CbD53842c5426634e7929541eC2318f3dCF7e;
    }
    
    /**
     * VER EL BALANCE DE USDC QUE TIENE ESTE CONTRATO
     * Útil para debugging y verificación
     */
    function getContractBalance() external view returns (uint256) {
        return USDC.balanceOf(address(this));
    }
}